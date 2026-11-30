# =============================================================================
# ANALISIS DATA KATEGORIK - BRFSS 2023 (CDC)
# -----------------------------------------------------------------------------
# Berkas : R/analisis_kategorik.R
# Data   : data/raw/LLCP2023.XPT  (unduh dari CDC, lihat dataset.md)
# Jalankan di RStudio: boleh. Jalankan di VSCode + ekstensi R: boleh.
#
#   - Seluruh berkas : Source("R/analisis_kategorik.R")
#   - Per bagian    : letakkan kursor di dalam bagian, lalu Ctrl+Enter
#
# Aturan kelompok (sprint.md):
#   - Semua angka berasal dari keluaran R di bawah; jangan dikarang.
#   - Kode "tidak tahu"/"menolak" -> NA, mengikuti codebook CDC.
#   - Kode & label di bawah masih ANDAIAN awal -> cocokkan dengan codebook.
# =============================================================================

# =============================== 0. KONFIGURASI ==============================

RESP_MN  <- "GENHLTH"   # respons multinomial (ordinal, 5 kategori)
RESP_CNT <- "MENTHLTH"  # respons cacahan (0-30 hari)
REF_LEVEL <- "Baik"     # kategori acuan model multinomial

# Prediktor yang dipakai di model (script hanya memakai yang benar-benar ada)
PREDICTOR <- c("SEXVAR", "EDUCA", "AGEG5YR")

# Batas baris untuk model yang lambat (NA = semua baris).
# BRFSS 2023 +/- 433.000 baris; glm.nb & zeroinfl cukup berat.
MAX_ROWS_MODEL <- 50000

set.seed(20261206)  # agar sampling replikasi

# ===================== 0.1. Deteksi folder project ==========================
# agar sama saja hasilnya dijalankan dari RStudio atau dari VSCode

find_project_dir <- function() {
  kand <- c(".", "..", "../..")
  rstudio_dir <- tryCatch(rstudioapi::getActiveProjectDirectory(),
                          error = function(e) NA_character_)
  kand <- c(kand, rstudio_dir)
  kand <- kand[!is.na(kand) & nzchar(kand)]
  for (d in kand) {
    if (file.exists(file.path(d, "sprint.md"))) return(normalizePath(d))
  }
  args <- commandArgs(trailingOnly = FALSE)
  f <- grep("--file=", args, value = TRUE)
  if (length(f) > 0) {
    return(dirname(normalizePath(sub("^--file=", "", f[1]))))
  }
  normalizePath(".")
}

PROJ <- find_project_dir()
setwd(PROJ)
cat("Folder project :", PROJ, "\n")
cat("Working dir    :", getwd(), "\n\n")

# ===================== 0.2. Paket (install otomatis bila perlu) ============
paket <- c("haven", "dplyr", "tidyr", "ggplot2", "nnet", "MASS", "pscl",
           "car", "broom", "survey", "janitor", "lmtest")

for (p in paket) {
  if (!requireNamespace(p, quietly = TRUE)) {
    cat("Memasang paket:", p, "...\n")
    install.packages(p, repos = "https://cloud.r-project.org")
  }
}
suppressPackageStartupMessages({
  library(haven); library(dplyr); library(tidyr); library(ggplot2)
  library(nnet); library(MASS); library(pscl); library(car); library(broom)
  library(survey); library(janitor); library(lmtest)
})

dir.create("output/tables",  recursive = TRUE, showWarnings = FALSE)
dir.create("output/figures", recursive = TRUE, showWarnings = FALSE)
dir.create("data/clean",   recursive = TRUE, showWarnings = FALSE)

# ============================== 1. BACA DATA ================================

XPT <- "data/raw/LLCP2023.XPT"

if (!file.exists(XPT)) {
  stop("Data utama tidak ditemukan: ", normalizePath(XPT), "\n\n",
       "Unduh LLCP2023XPT.zip dari CDC, ekstrak LLCP2023.XPT ke data/raw/.\n",
       "https://www.cdc.gov/brfss/annual_data/2023/files/LLCP2023XPT.zip\n",
       "Lihat dataset.md bagian 2. Jangan pakai salinan Kaggle.", call. = FALSE)
}

# Nama variabel BRFSS asli (WAJIB dicek di codebook23_llcp-v2-508)
VAR_ASLI <- c(
  RESP_MN, RESP_CNT,
  "_AGEG5YR", "SEXVAR", "EDUCA", "_INCOMG1",
  "_SMOKER3", "_BMI5CAT", "_TOLDHI2",
  "_LLCPWT", "_STSTR", "_PSU"
)

# Nama variabel BRFSS bisa ditulis "_NAMA", "X_NAMA", atau "NAMA" tergantung
# berkas (format XPT kadang menormalkan garis depan menjadi "X_").
# Cocokkan nama yang tersedia, lalu samakan semua ke bentuk tanpa prefiks.
norm_nama <- function(x) sub("^(X_|_)", "", x)

cari_var <- function(v, avail) {
  target <- norm_nama(v)
  kandidat <- avail[norm_nama(avail) == target]
  if (length(kandidat) == 0) return(NA_character_)
  kandidat[1]
}

peek <- read_xpt(XPT, n_max = 1)   # hanya header + 1 baris
avail <- names(peek)

nama_asli_map <- vapply(VAR_ASLI, cari_var, character(1), avail = avail)

var_tidak_ada <- names(nama_asli_map)[is.na(nama_asli_map)]
var_dipakai   <- unique(na.omit(nama_asli_map))

if (length(var_tidak_ada) > 0) {
  cat("Variabel TIDAK ada di berkas (dilewati, cek codebook):\n  ",
      paste(var_tidak_ada, collapse = ", "), "\n\n")
}

raw <- read_xpt(XPT, col_select = all_of(var_dipakai))
names(raw) <- norm_nama(names(raw))   # seragamkan: AGEG5YR, LLCPWT, ...

# Variabel yang tidak ada di berkas -> kolom kosong (NA) supaya pipeline lanjut
for (v in var_tidak_ada) {
  raw[[norm_nama(v)]] <- NA
}

cat("== 1. DATA MASUK ==\n")
cat("Baris :", nrow(raw), "\n")
cat("Kolom :", ncol(raw), "\n\n")

# =========================== 2. PEMBERSIHAN DATA ============================
# KODE & LABEL DI BAWAH PERLU DICOCOKKAN DENGAN CODEBOOK SEBELUM DIPAKAI FINAL.

dat <- raw %>%
  mutate(
    # ---- GENHLTH: 1-5, kode 7 (tidak tahu) & 9 (menolak) -> NA
    GENHLTH = ifelse(GENHLTH %in% 1:5, GENHLTH, NA_real_),
    GENHLTH = factor(GENHLTH, levels = 1:5,
                      labels = c("Sangat baik", "Baik", "Cukup",
                                 "Buruk", "Sangat buruk")),

    # ---- MENTHLTH: 1-30 hari, 88 (tidak ada hari) -> 0, 77/99 -> NA
    MENTHLTH = case_when(
      MENTHLTH == 88 ~ 0,
      MENTHLTH %in% 1:30 ~ as.numeric(MENTHLTH),
      TRUE ~ NA_real_
    ),

    # ---- AGEG5YR: 1-13 (kelompok 5 tahun), 23 = 80+, 77/99 -> NA
    AGEG5YR = ifelse(AGEG5YR %in% 1:13, AGEG5YR, NA_real_),
    AGEG5YR = factor(AGEG5YR, levels = 1:13,
                     labels = c("18-24",
                                sprintf("%d-%d", seq(25, 75, by = 5),
                                        seq(29, 79, by = 5)),
                                "80+")),

    # ---- SEXVAR
    SEXVAR = ifelse(SEXVAR %in% 1:2, SEXVAR, NA_real_),
    SEXVAR = factor(SEXVAR, levels = 1:2, labels = c("Laki-laki", "Perempuan")),

    # ---- EDUCA: 1-6, kode 9 (menolak) & 77/99 -> NA
    EDUCA = ifelse(EDUCA %in% 1:6, EDUCA, NA_real_),
    EDUCA = factor(EDUCA, levels = 1:6,
                   labels = c("Tidak sekolah", "SD ke bawah", "SMP", "SMA",
                              "Diploma/SMK", "Perguruan tinggi")),

    # ---- SMOKER3: 1-4, kode 7/9 -> NA
    SMOKER3 = ifelse(SMOKER3 %in% 1:4, SMOKER3, NA_real_),
    SMOKER3 = factor(SMOKER3, levels = 1:4,
                     labels = c("Tidak pernah", "Dulu", "Sebagian", "Setiap hari")),

    # ---- BMI5CAT: 1-4
    BMI5CAT = ifelse(BMI5CAT %in% 1:4, BMI5CAT, NA_real_),
    BMI5CAT = factor(BMI5CAT, levels = 1:4,
                     labels = c("Underweight", "Normal", "Overweight", "Obesitas"))
  )

# Buang variabel yang seluruhnya NA (lengkap dengan kolom hasil ifelse)
dat <- dat[, vapply(dat, function(x) !all(is.na(x)), logical(1))]

# --- Laporan data hilang ---------------------------------------------------
var_cek <- intersect(c(RESP_MN, RESP_CNT, "AGEG5YR", "SEXVAR", "EDUCA",
                       "SMOKER3", "BMI5CAT"), names(dat))

cat("== 2. DATA HILANG (sebelum complete-case) ==\n")
tab_hilang <- dat %>%
  summarise(across(all_of(var_cek),
                   ~ round(100 * mean(is.na(.x)), 2))) %>%
  pivot_longer(everything(), names_to = "Variabel", values_to = "Persen_hilang") %>%
  filter(Persen_hilang > 0) %>%
  arrange(desc(Persen_hilang))
print(as.data.frame(tab_hilang))
write.csv(as.data.frame(tab_hilang), "output/tables/tab00_data_hilang.csv",
          row.names = FALSE)

# --- Complete case ---------------------------------------------------------
var_cc <- intersect(c(var_cek, "LLCPWT", "STSTR", "PSU"), names(dat))
dat <- dat %>% filter(if_all(all_of(var_cc), ~ !is.na(.x)))

cat("\n== 2.1. JUMLAH BARIS ==\n")
cat("Sebelum complete-case :", nrow(raw), "\n")
cat("Sesudah complete-case :", nrow(dat), "\n")
cat("Terbuang              :", nrow(raw) - nrow(dat),
    sprintf("(%.1f%%)", 100 * (nrow(raw) - nrow(dat)) / nrow(raw)), "\n\n")

# --- Frekuensi (cek kategori yang sangat jarang) ---------------------------
cat("== 2.2. FREKUENSI ==\n")
tabel_sederhana <- function(x, nama) {
  tb <- table(x)
  df <- data.frame(Kategori = names(tb), n = as.integer(tb),
                   persen = round(100 * as.integer(tb) / sum(tb), 2),
                   stringsAsFactors = FALSE)
  names(df)[1] <- nama
  df
}
print(tabel_sederhana(dat[[RESP_MN]], RESP_MN))
cat("\n")
if (RESP_CNT %in% names(dat)) print(tabel_sederhana(dat[[RESP_CNT]], RESP_CNT))

saveRDS(dat, "data/clean/dat_clean.rds")
write.csv(head(dat, 100), "output/tables/tab00_cuplikan_data_100baris.csv",
          row.names = FALSE)
cat("\nTersimpan: data/clean/dat_clean.rds\n")

# --- Prediktor yang benar-benar bisa dipakai (ada & tidak semua NA) -------
pred_ada <- PREDICTOR[PREDICTOR %in% names(dat)]
pred_ada <- pred_ada[sapply(pred_ada, function(v) !all(is.na(dat[[v]])))]
if (length(pred_ada) == 0) {
  stop("Tidak ada prediktor yang bisa dipakai. Periksa nama variabel di section 1.",
       call. = FALSE)
}
cat("Prediktor yang dipakai:", paste(pred_ada, collapse = " + "), "\n\n")

# ================================ 3. EDA =====================================

cat("\n== 3. EKSPLORASI DATA ==\n\n")

# --- 3.1 Frekuensi + proporsi respons -------------------------------------
cat("--- Frekuensi & proporsi", RESP_MN, "---\n")
ft_resp <- tabel_sederhana(dat[[RESP_MN]], RESP_MN)
ft_resp$persen_teks <- paste0(ft_resp$persen, "%")
print(ft_resp)
write.csv(ft_resp, "output/tables/tab01_frekuensi_respons.csv", row.names = FALSE)

# --- 3.2 Kontingensi respons x prediktor ----------------------------------
for (v in pred_ada) {
  tb  <- table(dat[[RESP_MN]], dat[[v]])
  dfw <- as.data.frame.matrix(tb)
  ktab_pct <- adorn_percentages(dfw, "row")
  cat("\n--- Kontingensi", RESP_MN, "x", v, "(proporsi baris) ---\n")
  print(ktab_pct)
  write.csv(ktab_pct,
            file.path("output/tables", paste0("tab02_kontingensi_", v, ".csv")),
            row.names = TRUE)
}

# --- 3.3 Chi-square + cek frekuensi harapan -------------------------------
cat("\n\n--- Uji Chi-square (independensi) ---\n")
hasil_chi <- list()
for (v in pred_ada) {
  tb <- table(dat[[RESP_MN]], dat[[v]])
  tb <- tb[rowSums(tb) > 0, colSums(tb) > 0, drop = FALSE]
  cs <- suppressWarnings(chisq.test(tb))
  min_exp <- min(cs$expected)
  cat(sprintf("%-10s X2=%9.2f  df=%2d  p=%s  min(fk.harapan)=%6.2f %s\n",
              v, cs$statistic, cs$parameter,
              format.pval(cs$p.value, digits = 3, eps = 0.001),
              min_exp, ifelse(min_exp < 5, " <-- PERIKSA", "")))
  hasil_chi[[v]] <- data.frame(
    Variabel = v, X2 = unname(cs$statistic), df = unname(cs$parameter),
    p_value = cs$p.value, min_expected = min_exp,
    caution = ifelse(min_exp < 5, "Ada ekspektasi < 5", "OK"),
    stringsAsFactors = FALSE
  )
}
write.csv(do.call(rbind, hasil_chi), "output/tables/tab03_chi_square.csv",
          row.names = FALSE)

# --- 3.4 Deskripsi respons cacahan (cek overdispersi) ----------------------
if (RESP_CNT %in% names(dat)) {
  v <- dat[[RESP_CNT]]
  cat("\n--- Deskripsi", RESP_CNT, "(cacahan 0-30 hari) ---\n")
  cat("Mean            :", round(mean(v), 3), "\n")
  cat("Variance        :", round(var(v), 3), "\n")
  cat("Rasio var/mean  :", round(var(v) / mean(v), 3),
      "(>1 = indikasi overdispersi)\n")
  cat("Proporsi nol    :", round(100 * mean(v == 0), 2), "%\n")
  cat("Min / Maks      :", min(v), "/", max(v), "\n")
  print(summary(v))
}

# --- 3.5 Grafik ------------------------------------------------------------
cat("\n--- Membuat grafik ---\n")
p1 <- ggplot(dat, aes(x = .data[[RESP_MN]], fill = SEXVAR)) +
  geom_bar(position = "dodge") +
  labs(title = paste("Distribusi", RESP_MN, "menurut Jenis Kelamin"),
       x = RESP_MN, y = "Jumlah Responden", fill = "Jenis Kelamin") +
  theme_minimal(base_size = 12) +
  theme(axis.text.x = element_text(angle = 20, hjust = 1))
ggsave("output/figures/gambar1_distribusi_respons.png", p1,
       width = 8, height = 5, dpi = 300)

if (RESP_CNT %in% names(dat)) {
  p2 <- ggplot(dat, aes(x = .data[[RESP_CNT]])) +
    geom_histogram(binwidth = 1, fill = "#2E86AB", color = "white") +
    labs(title = paste("Distribusi", RESP_CNT, "(hari kesehatan mental buruk)"),
         x = paste(RESP_CNT, "(hari)"), y = "Jumlah Responden") +
    theme_minimal(base_size = 12)
  ggsave("output/figures/gambar2_histogram_cacahan.png", p2,
         width = 8, height = 4.5, dpi = 300)

  p3 <- ggplot(dat, aes(x = .data[[RESP_CNT]], fill = SEXVAR)) +
    geom_histogram(binwidth = 1, position = "dodge") +
    labs(title = paste("Distribusi", RESP_CNT, "menurut Jenis Kelamin"),
         x = paste(RESP_CNT, "(hari)"), y = "Jumlah Responden", fill = "Jenis Kelamin") +
    theme_minimal(base_size = 12)
  ggsave("output/figures/gambar3_cacahan_by_sex.png", p3,
         width = 8, height = 4.5, dpi = 300)
}

# ===================== 4. ASUMSI & MULTIKOLINEARITAS ========================

cat("\n\n== 4. PEMERIKSAAN ASUMSI ==\n\n")

# --- 4.1 Multikolinearitas (VIF) pada model pembanding biner -------------
dat$y_biner <- as.numeric(as.numeric(dat[[RESP_MN]]) > 2)
m_vif <- glm(y_biner ~ ., data = dat[, c("y_biner", pred_ada)], family = binomial)
cat("--- VIF (model pembanding biner) ---\n")
print(vif(m_vif))

# --- 4.2 Poisson vs Binomial Negatif -------------------------------------
if (RESP_CNT %in% names(dat)) {
  d_nb <- dat
  if (!is.null(MAX_ROWS_MODEL) && nrow(d_nb) > MAX_ROWS_MODEL) {
    d_nb <- slice_sample(d_nb, n = MAX_ROWS_MODEL)
    cat("\n[CATATAN] Model cacahan dijalankan pada sampel acak",
        format(nrow(d_nb), big.mark = ","), "baris demi efisiensi.\n")
  }

  f_cnt <- reformulate(pred_ada, response = RESP_CNT)
  cat("\n--- Poisson vs Binomial Negatif ---\n")
  pois <- glm(f_cnt, family = poisson, data = d_nb)
  nb   <- glm.nb(f_cnt, data = d_nb)

  cat("Deviance/df Poisson:", round(deviance(pois) / df.residual(pois), 3),
      "(>1 berarti overdispersi)\n")
  mu <- fitted(pois)
  pearson_disp <- sum((d_nb[[RESP_CNT]] - mu)^2 / mu) / df.residual(pois)
  cat("Dispersi Pearson  :", round(pearson_disp, 3), "\n")

  cat("\nLRT Poisson vs NB:\n")
  print(lrtest(pois, nb))
  cat("\nAIC:\n")
  print(AIC(pois, nb))
  cat("Theta (parameter overdispersi NB):", round(nb$theta, 4), "\n")

  write.csv(tidy(nb, exponentiate = TRUE, conf.int = TRUE),
            "output/tables/tab04_irr_binomial_negatif.csv", row.names = FALSE)

  cat("\n--- Perbandingan NB vs Zero-Inflated NB ---\n")
  # bagian "|" = model bagian nol (struktur peluang mengalami nol)
  rhs <- paste(pred_ada, collapse = " + ")
  f_zero <- as.formula(paste(RESP_CNT, "~", rhs, "|", pred_ada[1]))
  zinb <- try(zeroinfl(f_zero, dist = "negbin", data = d_nb), silent = TRUE)
  if (!inherits(zinb, "try-error")) {
    print(vuong(nb, zinb))
    print(AIC(nb, zinb))
  } else {
    cat("zeroinfl gagal dijalankan (turunkan MAX_ROWS_MODEL):\n", zinb, "\n")
  }
}

# ======================= 5. MODEL UTAMA (MULTINOMIAL) =======================

cat("\n\n== 5. REGRESI LOGISTIK MULTINOMIAL ==\n\n")

dat[[RESP_MN]] <- relevel(factor(dat[[RESP_MN]]), ref = REF_LEVEL)
cat("Kategori acuan:", REF_LEVEL, "\n\n")

f_mn <- reformulate(pred_ada, response = RESP_MN)

m0 <- multinom(as.formula(paste(RESP_MN, "~ 1")), data = dat, trace = FALSE)
m1 <- multinom(f_mn, data = dat, trace = FALSE, maxit = 300)

cat("--- Uji model keseluruhan (LRT) ---\n")
a_mn <- anova(m0, m1)
print(a_mn)
p_lrt <- a_mn[["Pr(Chi)"]][2]
cat("\n--- AIC ---\n")
print(AIC(m0, m1))

cat("\n--- Uji per prediktor (Anova type II) ---\n")
print(car::Anova(m1, type = "II"))

# --- RRR + CI 95% ----------------------------------------------------------
s  <- summary(m1)
z  <- s$coefficients / s$standard.errors
p  <- 2 * (1 - pnorm(abs(z)))
rrr <- exp(coef(m1))
ci_l <- exp(coef(m1) - 1.96 * s$standard.errors)
ci_u <- exp(coef(m1) + 1.96 * s$standard.errors)

tab_rrr <- data.frame(
  Respons  = rep(rownames(rrr), times = ncol(rrr)),
  Kategori = rep(colnames(rrr), each = nrow(rrr)),
  RRR      = as.vector(rrr),
  CI_lower = as.vector(ci_l),
  CI_upper = as.vector(ci_u),
  z        = as.vector(z),
  p_value  = as.vector(p),
  row.names = NULL
)
cat("\n--- Relative Risk Ratio (RRR) + CI 95% ---\n")
print(tab_rrr, digits = 4)
write.csv(tab_rrr, "output/tables/tab05_rrr_multinomial.csv", row.names = FALSE)

# Sanity check: CI harus selalu membungkus estimat. Kalau tidak, ada kesalahan
# hitung matriks (mis. cbind yang menambah kolom alih-alih menumpuk baris).
if (!all(tab_rrr$CI_lower <= tab_rrr$RRR & tab_rrr$RRR <= tab_rrr$CI_upper)) {
  stop("PERINGATAN: CI tidak membungkus RRR pada tab05. Periksa perhitungan matriks.")
}

# --- Model ordinal pembanding ---------------------------------------------
cat("\n--- Model ordinal (polr) sebagai pembanding ---\n")
pol <- try(MASS::polr(f_mn, data = dat, Hess = TRUE), silent = TRUE)
if (!inherits(pol, "try-error")) {
  print(summary(pol))
  cat("AIC polr      :", round(AIC(pol), 2), "\n")
  cat("AIC multinom :", round(AIC(m1), 2), "\n")
} else {
  cat("polr gagal dijalankan:", pol, "\n")
}

# --- Kecocokan model -------------------------------------------------------
cat("\n--- Evaluasi kecocokan model ---\n")
pred <- factor(predict(m1, type = "class"), levels = levels(dat[[RESP_MN]]))
akurasi <- mean(pred == dat[[RESP_MN]])
pseudo_r2 <- 1 - as.numeric(logLik(m1)) / as.numeric(logLik(m0))
cat("Akurasi klasifikasi :", round(akurasi, 4), "\n")
cat("Pseudo R2 (McFadden):", round(pseudo_r2, 4), "\n")

tab_conf <- as.data.frame(table(Prediiksi = pred, Aktual = dat[[RESP_MN]]))
print(tab_conf)
write.csv(tab_conf, "output/tables/tab06_klasifikasi.csv", row.names = FALSE)

# ================== 6. ANALISIS SENSITIVITAS: BOBOT SURVEI ==================

cat("\n\n== 6. ANALISIS SENSITIVITAS (bobot survei) ==\n\n")

if (all(c("LLCPWT", "STSTR", "PSU") %in% names(dat))) {
  des <- svydesign(ids = ~PSU, strata = ~STSTR, weights = ~LLCPWT,
                   data = dat, nest = TRUE)

  cat("--- Proporsi respons berbobot (perbandingan dengan tanpa bobot) ---\n")
  tab_bobot <- svytable(as.formula(paste0("~ `", RESP_MN, "`")), design = des)
  print(tab_bobot)
  print(round(prop.table(tab_bobot) * 100, 2))
  cat("\nCI 95% tiap kategori:\n")
  ci_tab <- data.frame(Kategori = character(0), Persen = numeric(0),
                       CI_bawah = numeric(0), CI_atas = numeric(0),
                       stringsAsFactors = FALSE)
  for (l in levels(dat[[RESP_MN]])) {
    ci <- svyciprop(as.formula(paste0("~ I(`", RESP_MN, "` == \"", l, "\")")),
                     design = des, method = "xlogit")
    batas <- attr(ci, "ci")
    cat(sprintf("  %-14s %.2f%%  (95%% CI %.2f%% - %.2f%%)\n",
                l, as.numeric(ci) * 100, batas[1] * 100, batas[2] * 100))
    ci_tab <- rbind(ci_tab, data.frame(
      Kategori = l, Persen = round(as.numeric(ci) * 100, 2),
      CI_bawah = round(batas[1] * 100, 2), CI_atas = round(batas[2] * 100, 2),
      stringsAsFactors = FALSE))
  }
  write.csv(ci_tab, "output/tables/tab07_proporsi_berbobot.csv", row.names = FALSE)

  cat("\n--- Multinomial berbobot (bobot masuk sebagai weights) ---\n")
  cat("Catatan: titik estimasi sudah memperhitungkan bobot; standar error di bawah\n")
  cat("belum memperhitungkan efek strata/PSU. Bandingkan dengan model tanpa bobot.\n")
  cat("Bobot dinormalkan ke rata-rata 1 (bobot relatif) agar n.eff. tetap = jumlah baris;\n")
  cat("jika dibiarkan mentah, SE jadi terlalu kecil karena bobot diperlakukan\n")
  cat("sebagai jumlah kasus efektif.\n\n")
  w_rel <- dat[["LLCPWT"]] / mean(dat[["LLCPWT"]])
  m1_berbobot <- multinom(f_mn, data = dat, weights = w_rel,
                           trace = FALSE, maxit = 300)
  s_b <- summary(m1_berbobot)
  rrr_b <- exp(coef(m1_berbobot))
  # PENTING: hitung batas atas & bawah sebagai matriks terpisah.
  # cbind() pada dua matriks menambah KOLOM, bukan menumpuk baris.
  ci_b_lo <- exp(coef(m1_berbobot) - 1.96 * s_b$standard.errors)
  ci_b_hi <- exp(coef(m1_berbobot) + 1.96 * s_b$standard.errors)
  print(round(rrr_b, 4))
  cat("\nKoefisien model tanpa bobot untuk perbandingan:\n")
  print(round(exp(coef(m1)), 4))

  # tabel perbandingan RRR tanpa bobot vs dengan bobot -> dipakai di Bab IV
  tab_bobot_rrr <- data.frame(
    Respons  = rep(rownames(rrr_b), times = ncol(rrr_b)),
    Kategori = rep(colnames(rrr_b), each = nrow(rrr_b)),
    RRR_tanpa_bobot = as.vector(exp(coef(m1))),
    RRR_dengan_bobot = as.vector(rrr_b),
    CI_bawah = as.vector(ci_b_lo),
    CI_atas  = as.vector(ci_b_hi),
    row.names = NULL
  )
  write.csv(tab_bobot_rrr, "output/tables/tab08_perbandingan_bobot.csv",
            row.names = FALSE)

  if (!all(tab_bobot_rrr$CI_bawah <= tab_bobot_rrr$RRR_dengan_bobot &
           tab_bobot_rrr$RRR_dengan_bobot <= tab_bobot_rrr$CI_atas)) {
    stop("PERINGATAN: CI tidak membungkus RRR pada tab08. Periksa perhitungan matriks.")
  }

  cat("\n--- Model cacahan berbobot (svyglm, quasipoisson) ---\n")
  if (RESP_CNT %in% names(dat)) {
    f_cnt <- reformulate(pred_ada, response = RESP_CNT)
    svy_cnt <- svyglm(f_cnt, design = des, family = quasipoisson)
    print(summary(svy_cnt)$coefficients)
  }
} else {
  cat("Variabel bobot (_LLCPWT/_STSTR/_PSU) tidak lengkap; bagian ini dilewati.\n")
}

# ================================ 7. OUTPUT =================================

cat("\n\n== 7. BERKAS KELUARAN ==\n")
print(list.files("output", recursive = TRUE))

sink("output/sessionInfo.txt")
print(sessionInfo())
sink()

cat("\n== RINGKASAN UNTUK LAPORAN (Bab IV) ==\n")
cat("Jumlah baris analisis :", nrow(dat), "\n")
cat("Respons / acuan        :", RESP_MN, "/", REF_LEVEL, "\n")
cat("Model                  : multinomial ~", paste(pred_ada, collapse = " + "), "\n")
cat("LRT model penuh, p     :", signif(p_lrt, 4), "\n")
cat("Pseudo R2 (McFadden)   :", round(pseudo_r2, 4), "\n")
cat("Akurasi klasifikasi    :", round(akurasi, 4), "\n\n")
cat("Tulis laporan dengan kalimat sendiri; jangan menempel keluaran ini mentah.\n")

# =============================================================================
# CATATAN UNTUK KELOMPOK
# -----------------------------------------------------------------------------
# 1. Ganti RESP_MN / RESP_CNT / PREDICTOR sesuai tema (dataset.md bagian 6).
# 2. Cocokkan SEMUA kode & label dengan codebook CDC 2023. Nama variabel dan
#    kode kategori bisa berbeda antar tahun (mis. EDUCA, _INCOMG1).
# 3. Kategori respons yang sangat jarang digabung di bagian 2; tulis alasannya.
# 4. polr (ordinal) mengasumsikan odds proporsional. Bandingkan dengan
#    multinomial, lalu jelaskan alasan memilih salah satunya.
# 5. Multinomial mengasumsikan independensi; desain survei bisa melanggarnya.
#    Bagian 6 (bobot survei) adalah analisis sensitivitas untuk hal itu.
# 6. MENTHLTH dibatasi 0-30 hari, bukan cacahan tak terbatas -> bahas di
#    keterbatasan laporan.
# 7. Dengan >400 ribu baris, hampir semua p-value signifikan. Fokus pada
#    ukuran efek (RRR/IRR + CI) dan makna praktisnya.
# =============================================================================
