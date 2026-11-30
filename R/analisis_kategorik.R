# =============================================================================
# ANALISIS DATA KATEGORIK - BRFSS 2023 (CDC)
# -----------------------------------------------------------------------------
# Berkas  : R/analisis_kategorik.R
# Data    : data/raw/LLCP2023.XPT (unduh dari CDC, lihat dataset.md)
# RStudio : boleh. VSCode + ekstensi R (REditorSupport): boleh.
#
# Jalankan seluruh berkas: Source("R/analisis_kategorik.R")
# Jalankan bertahap:letakkan kursor di dalam satu bagian lalu Ctrl+Enter
#
# Catatan penting (lihat sprint.md):
#   - Semua angka yang muncul di keluaran berasal dari eksekusi kode ini.
#   - Jangan mengarang angka; salin keluaran R apa adanya ke lampiran.
#   - Kode "tidak tahu"/"menolak" diubah jadi NA sesuai codebook.
#   - Bagian-bagian bisa dilewati dengan mengulang variabel ini.
# =============================================================================

# =============================== 0. KONFIGURASI ==============================

# Variabel respons multinomial (ordinal, 5 kategori) - pilih satu tema
RESP_MN  <- "GENHLTH"

# Variabel respons cacahan (0-30 hari) - dipakai bila tema memerlukan
RESP_CNT <- "MENTHLTH"

# Kategori acuan untuk model multinomial (harus salah satu level RESP_MN)
REF_LEVEL <- "Baik"

# Jumlah maksimum baris untuk model yang lambat (NA = pakai semua baris).
# BRFSS 2023 punya +/- 433.000 baris; glm.nb dan zeroinfl cukup berat.
MAX_ROWS_MODEL <- 50000

# Benih acak agar hasil replikasi (sampling)
set.seed(20261206)

# ====================== 0.1. Deteksi folder project ==========================
# Supaya jalan sama saja dari RStudio (working dir = project) maupun
# dari VSCode (working dir bisa berbeda). K Searching satu folder induk yang
# berisi sprint.md.

find_project_dir <- function() {
 候选 <- c(".", "..", "../..", rstudioapi::getActiveProjectDirectory())
  候选 <- 候选[!is.na(候选)]
  for (d in 候选) {
    if (file.exists(file.path(d, "sprint.md"))) return(normalizePath(d))
  }
  # fallback: folder berkas skrip ini
  args <- commandArgs(trailingOnly = FALSE)
  f <- grep("--file=", args, value = TRUE)
  if (length(f) > 0) {
    p <- dirname(normalizePath(sub("--file=", "", f[1])))
    return(p)
  }
  normalizePath(".")
}

PROJ <- find_project_dir()
setwd(PROJ)
cat("Folder project :", PROJ, "\n")
cat("Working dir    :", getwd(), "\n\n")

# ===================== 0.2. Paket (install otomatis bila perlu) ============
paket <- c("haven", "dplyr", "tidyr", "ggplot2", "nnet", "MASS", "pscl",
           "car", "broom", "survey", "janitor", "knitr", "lmtest", "vcd")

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

# Folder keluaran
dir.create("output/tables",  recursive = TRUE, showWarnings = FALSE)
dir.create("output/figures", recursive = TRUE, showWarnings = FALSE)
dir.create("data/clean",   recursive = TRUE, showWarnings = FALSE)

# ============================== 1. BACA DATA ================================

XPT <- "data/raw/LLCP2023.XPT"

if (!file.exists(XPT)) {
  stop(
    "Data utama tidak ditemukan di: ", normalizePath(XPT),
    "\n\nUnduh LLCP2023XPT.zip dari CDC, ekstrak LLCP2023.XPT ke folder data/raw/.\n",
    "Link: https://www.cdc.gov/brfss/annual_data/2023/files/LLCP2023XPT.zip\n",
    "Lihat dataset.md bagian 2. Jangan pakai salinan Kaggle."
  )
}

# Nama variabel BRFSS asli (cek codebook23_llcp-v2-508 sebelum dipakai)
VAR_ASLI <- c(
  RESP_MN, RESP_CNT,
  "_AGEG5YR", "SEXVAR", "EDUCA", "_INCOMG1", "EMPLOY1",
  "_SMOKER3", "_BMI5CAT", "_TOLDHI2", "_TOLDHI3",
  "_LLCPWT", "_STSTR", "_PSU", "_FINWT8"
)

# Hanya baca kolom yang benar-benar ada di berkas
peek <- read_xpt(XPT, n_max = 1)
VAR_PAKAI <- intersect(VAR_ASLI, names(peek))
VAR_HILANG <- setdiff(VAR_ASLI, names(peek))

if (length(VAR_HILANG) > 0) {
  cat("Variabel tidak ditemukan di berkas (dilewati):\n  ",
      paste(VAR_HILANG, collapse = ", "), "\n")
  cat("-> Cek codebook untuk nama yang benar.\n\n")
}

raw <- read_xpt(XPT, col_select = all_of(VAR_PAKAI))

# Nama berawalan garis bawah sering bermasalah di R -> dibersihkan
names(raw) <- sub("^_", "", names(raw))

cat("== 1. DATA MASUK ==\n")
cat("Baris  :", nrow(raw), "\n")
cat("Kolom  :", ncol(raw), "\n\n")

# =========================== 2. PEMBERSIHAN DATA ============================
# PERHATIAN: kode di bawah adalah ANDAIAN awal. Cocokkan dengan codebook
# (codebook23_llcp-v2-508) sebelum dipakai final, lalu perbarui labelnya.

# Kode "tidak tahu" / "menolak" / blank -> NA, lalu jadi factor berlabel
dat <- raw %>%
  mutate(
    # ---- Respons multinomial: GENHLTH 1-5, 7 & 9 -> NA
    GENHLTH = ifelse(GENHLTH %in% 1:5, GENHLTH, NA_real_),
    GENHLTH = factor(GENHLTH, levels = 1:5,
                      labels = c("Sangat baik", "Baik", "Cukup", "Buruk", "Sangat buruk")),

    # ---- Respons cacahan: MENTHLTH 1-30 hari, 88 -> 0, 77/99 -> NA
    MENTHLTH = case_when(
      MENTHLTH == 88 ~ 0,
      MENTHLTH %in% 1:30 ~ as.numeric(MENTHLTH),
      TRUE ~ NA_real_
    ),

    # ---- Umur: 1-13 kelompok 5 tahun, 23 = 80+, 77/99 -> NA
    AGEG5YR = ifelse(AGEG5YR %in% 1:13, AGEG5YR, NA_real_),
    AGEG5YR = factor(AGEG5YR, levels = 1:13,
                     labels = c(paste("18-", seq(23, 78, by = 5)),
                               "80+")),

    # ---- Jenis kelamin
    SEXVAR = ifelse(SEXVAR %in% 1:2, SEXVAR, NA_real_),
    SEXVAR = factor(SEXVAR, levels = 1:2, labels = c("Laki-laki", "Perempuan")),

    # ---- Pendidikan: 1-6, 9 = unwilling, 77/99 -> NA
    EDUCA = ifelse(EDUCA %in% 1:6, EDUCA, NA_real_),
    EDUCA = factor(EDUCA, levels = 1:6,
                   labels = c("Tidak sekolah", "SD ke bawah", "SMP",
                              "SMA", "Diploma/SMK", "Perguruan tinggi")),

    # ---- Status smokesmoking 1-4 (kode 7/9 -> NA)
    SMOKER3 = ifelse(SMOKER3 %in% 1:4, SMOKER3, NA_real_),
    SMOKER3 = factor(SMOKER3, levels = 1:4,
                     labels = c("Tidak pernah", "Former", "Sebagian", "Setiap hari")),

    # ---- BMI 1-4
    BMI5CAT = ifelse(BMI5CAT %in% 1:4, BMI5CAT, NA_real_),
    BMI5CAT = factor(BMI5CAT, levels = 1:4,
                     labels = c("Underweight", "Normal", "Overweight", "Obesitas"))
  )

# --- Laporan data hilang per variabel --------------------------------------
cat("== 2. DATA HILANG (sebelum complete-case) ==\n")
tab_hilang <- dat %>%
  summarise(across(everyone(),
                   ~ round(100 * mean(is.na(.x)), 2))) %>%
  pivot_longer(everything(), names_to = "Variabel", values_to = "Persen_hilang") %>%
  filter(Persen_hilang > 0) %>%
  arrange(desc(Persen_hilang))
print(as.data.frame(tab_hilang))

# --- Complete case untuk variabel yang dipakai ------------------------------
VAR_ANALISIS <- intersect(c(RESP_MN, RESP_CNT, "AGEG5YR", "SEXVAR", "EDUCA",
                            "SMOKER3", "BMI5CAT", "LLCPWT", "STSTR", "PSU"),
                          names(dat))

dat <- dat %>% filter(if_all(all_of(VAR_ANALISIS), ~ !is.na(.x)))

cat("\n== 2.1. JUMLAH BARIS ==\n")
cat("Sebelum complete-case :", nrow(raw), "\n")
cat("Sesudah complete-case :", nrow(dat), "\n")
cat("Terbuang              :", nrow(raw) - nrow(dat),
    sprintf("(%.1f%%)", 100 * (nrow(raw) - nrow(dat)) / nrow(raw)), "\n\n")

# --- Cek frekuensi kategori (kategori sangat kecil akan digabung) -----------
cat("== 2.2. FREKUENSI RESPONS ==\n")
print(tabyl(dat, RESP_MN))
cat("\n")
print(tabyl(dat, RESP_CNT))

# Simpan data bersih
saveRDS(dat, "data/clean/dat_clean.rds")
cat("\nTersimpan: data/clean/dat_clean.rds\n\n")

# ================================ 3. EDA =====================================

cat("== 3. EKSPLORASI DATA ==\n\n")

# --- 3.1 Tabel frekuensi respons + proporsi -------------------------------
cat("--- Frekuensi & proporsi", RESP_MN, "---\n")
ft_resp <- dat %>% tabyl(RESP_MN) %>% adorn_pct_formatting()
print(ft_resp)
write.csv(as.data.frame(ft_resp), "output/tables/tab01_frekuensi_respons.csv", row.names = FALSE)

# --- 3.2 Tabel kontingensi respons x tiap prediktor ------------------------
prediktor <- intersect(c("SEXVAR", "EDUCA", "AGEG5YR", "SMOKER3", "BMI5CAT"),
                       names(dat))

for (v in prediktor) {
  cat("\n--- Kontingensi", RESP_MN, "x", v, "(baris %) ---\n")
  ktab <- dat %>% tabyl(.data[[RESP_MN]], .data[[v]]) %>%
    adorn_percentages("row")
  print(ktab)
  write.csv(as.data.frame(ktab),
            file.path("output/tables", paste0("tab02_kontingensi_", v, ".csv")),
            row.names = FALSE)
}

# --- 3.3 Uji chi-square + cek frekuensi harapan ----------------------------
cat("\n\n--- Uji Chi-square (independensi) ---\n")
hasil_chi <- list()
for (v in prediktor) {
  tb <- table(dat[[RESP_MN]], dat[[v]])
  # buang kolom dengan frekuensi 0 agar chi2 tidak error
  tb <- tb[, colSums(tb) > 0, drop = FALSE]
  tb <- tb[rowSums(tb) > 0, drop = FALSE]
  cs <- suppressWarnings(chisq.test(tb))
  min_exp <- min(cs$expected)
  cat(sprintf("%-10s X2=%8.2f  df=%2d  p=%s  min(fk.harapan)=%.2f %s\n",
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
  cat("\n--- Deskripsi", RESP_CNT, "(cacahan 0-30 hari) ---\n")
  v <- dat[[RESP_CNT]]
  cat("Mean          :", round(mean(v), 3), "\n")
  cat("Variance      :", round(var(v), 3), "\n")
  cat("Rasio var/mean:", round(var(v) / mean(v), 3), " (>1 indikasi overdispersi)\n")
  cat("Proporsi nol  :", round(100 * mean(v == 0), 2), "%\n")
  cat("Min/Maks      :", min(v), "/", max(v), "\n")
  print(summary(v))
}

# --- 3.5 Grafik -------------------------------------------------------------
cat("\n--- Membuat grafik ---\n")
p1 <- ggplot(dat, aes(x = .data[[RESP_MN]], fill = SEXVAR)) +
  geom_bar(position = "dodge") +
  labs(title = paste("Distribusi", RESP_MN, " menurut Jenis Kelamin"),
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
    labs(title = paste("Distribusi", RESP_CNT, " menurut Jenis Kelamin"),
         x = paste(RESP_CNT, "(hari)"), y = "Jumlah Responden", fill = "Jenis Kelamin") +
    theme_minimal(base_size = 12)
  ggsave("output/figures/gambar3_cacahan_by_sex.png", p3,
         width = 8, height = 4.5, dpi = 300)
}

# ===================== 4. UJI ASUMSI & MULTIKOLINEARITAS ====================

cat("\n== 4. ASUMSI MODEL ==\n\n")

# --- 4.1 Multikolinearitas: VIF pada model pembanding (logit biner) -------
if (all(c("SEXVAR", "EDUCA", "AGEG5YR") %in% names(dat))) {
  m_vif <- glm(as.numeric(GENHLTH > 2) ~ SEXVAR + EDUCA + AGEG5YR,
               data = dat, family = binomial)
  cat("--- VIF (model pembanding biner) ---\n")
  print(vif(m_vif))
}

# --- 4.2 Kesesuaian respons cacahan: Poisson vs NB -------------------------
if (RESP_CNT %in% names(dat)) {
  d_nb <- dat
  if (!is.null(MAX_ROWS_MODEL) && nrow(d_nb) > MAX_ROWS_MODEL) {
    d_nb <- slice_sample(d_nb, n = MAX_ROWS_MODEL)
    cat("\n[CATATAN] Model cacahan dijalankan pada sampel acak",
        format(nrow(d_nb), big.mark = ","), "baris untuk efisiensi.\n")
  }

  cat("\n--- Poisson vs Binomial Negatif ---\n")
  pois <- glm(MENTHLTH ~ SEXVAR + EDUCA + AGEG5YR, family = poisson, data = d_nb)
  nb   <- glm.nb(MENTHLTH ~ SEXVAR + EDUCA + AGEG5YR, data = d_nb)

  cat("Deviance/df Poisson:", round(deviance(pois) / df.residual(pois), 3),
      "(>1 berarti overdispersi)\n")
  cat("\nLRT Poisson vs NB:\n")
  print(lrtest(pois, nb))
  cat("\nAIC:\n")
  print(AIC(pois, nb))

  tab_nb <- tidy(nb, exponentiate = TRUE, conf.int = TRUE)
  write.csv(tab_nb, "output/tables/tab04_irr_binomial_negatif.csv", row.names = FALSE)

  # Uji overdispersi formal (auxiliary regression)
  cat("\n--- Uji overdispersi (Cameron-Trivedi) ---\n")
  aux <- glm(I(as.numeric(GENHLTH > 2)) ~ SEXVAR + EDUCA + AGEG5YR,
             data = d_nb, family = binomial)
  print(cameron.trap(pois, aux))

  # Zero-inflated / hurdle
  cat("\n--- Perbandingan NB vs Zero-Inflated NB ---\n")
  zinb <- try(zeroinfl(MENTHLTH ~ SEXVAR + EDUCA + AGEG5YR | SEXVAR + EDUCA,
                       data = d_nb, dist = "negbin"), silent = TRUE)
  if (!inherits(zinb, "try-error")) {
    print(vuong(nb, zinb))
    print(AIC(nb, zinb))
  } else {
    cat("zeroinfl gagal dijalankan (coba turunkan MAX_ROWS_MODEL):\n", zinb, "\n")
  }
}

# ======================= 5. MODEL UTAMA (MULTINOMIAL) =======================

cat("\n\n== 5. REGRESI LOGISTIK MULTINOMIAL ==\n\n")

# Kategori acuan
dat[[RESP_MN]] <- relevel(factor(dat[[RESP_MN]]), ref = REF_LEVEL)
cat("Kategori acuan:", REF_LEVEL, "\n\n")

# Model tanpa prediktor (model nul) dan model penuh
m0 <- multinom(as.formula(paste(RESP_MN, "~ 1")), data = dat, trace = FALSE)
m1 <- multinom(as.formula(paste(RESP_MN, "~ SEXVAR + EDUCA + AGEG5YR")),
               data = dat, trace = FALSE, maxit = 300)

cat("--- Uji model keseluruhan (LRT) ---\n")
print(anova(m0, m1))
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
  Respons     = rep(rownames(rrr), times = ncol(rrr)),
  Kategori    = rep(colnames(rrr), each = nrow(rrr)),
  RRR         = as.vector(rrr),
  CI_lower    = as.vector(ci_l),
  CI_upper    = as.vector(ci_u),
  z           = as.vector(z),
  p_value     = as.vector(p),
  row.names   = NULL
)
cat("\n--- Relative Risk Ratio (RRR) + CI 95% ---\n")
print(tab_rrr, digits = 4)
write.csv(tab_rrr, "output/tables/tab05_rrr_multinomial.csv", row.names = FALSE)

# --- Model ordinal pembanding ---------------------------------------------
cat("\n--- Model ordinal (polr) sebagai pembanding ---\n")
pol <- try(MASS::polr(as.formula(paste(RESP_MN, "~ SEXVAR + EDUCA + AGEG5YR")),
                      data = dat, Hess = TRUE), silent = TRUE)
if (!inherits(pol, "try-error")) {
  print(summary(pol))
  cat("AIC polr :", AIC(pol), "\n")
  cat("AIC multinom:", AIC(m1), "\n")
} else {
  cat("polr gagal:", pol, "\n")
}

# --- Kesesuaian model ------------------------------------------------------
cat("\n--- Evaluasi kecocokan model ---\n")
pred <- predict(m1, type = "class")
cat("Akurasi klasifikasi :", round(mean(pred == dat[[RESP_MN]]), 4), "\n")
cat("Pseudo R2 (McFadden):",
    round(1 - as.numeric(logLik(m1)) / as.numeric(logLik(m0)), 4), "\n")

tab_conf <- table(Prediksi = pred, Aktual = dat[[RESP_MN]])
print(tab_conf)
write.csv(as.data.frame(tab_conf), "output/tables/tab06_klasifikasi.csv", row.names = FALSE)

# ================== 6. ANALISIS SENSITIVITAS: BOBOT SURVEI ==================

cat("\n\n== 6. ANALISIS SENSITIVITAS (bobot survei) ==\n\n")

if (all(c("LLCPWT", "STSTR", "PSU") %in% names(dat))) {
  des <- svydesign(ids = ~PSU, strata = ~STSTR, weights = ~LLCPWT,
                   data = dat, nest = TRUE)
  cat("--- Proporsi respons berbobot (perbandingan dengan tanpa bobot) ---\n")
  svy_prop <- svytab(~ GENHLTH, design = des)
  print(svy_prop)
  write.csv(as.data.frame(svy_prop), "output/tables/tab07_proporsi_berbobot.csv",
            row.names = FALSE)

  cat("\n--- Multinomial berbobot (svyglm) ---\n")
  svy_mn <- svyglm(as.formula(paste(RESP_MN, "~ SEXVAR + EDUCA + AGEG5YR")),
                   design = des, family = quasimultinomial)
  print(summary(svy_mn)$coefficients)
} else {
  cat("Variabel bobot (_LLCPWT/_STSTR/_PSU) tidak ada di data aktif; dilewati.\n")
}

# ================================ 7. OUTPUT =================================

cat("\n\n== 7. BERKAS KELUARAN ==\n")
list.files("output", recursive = TRUE)

# Reprodyusibilitas
sink("output/sessionInfo.txt")
print(sessionInfo())
sink()
cat("\nTersimpan: output/sessionInfo.txt\n")

# Ringkasan untuk laporan (angka-angka ini yang dipakai di Bab IV)
cat("\n== RINGKASAN UNTUK LAPORAN ==\n")
cat("Jumlah baris analisis :", nrow(dat), "\n")
cat("Respons               :", RESP_MN, "| acuan:", REF_LEVEL, "\n")
cat("Model                 : multinomial ~ SEXVAR + EDUCA + AGEG5YR\n")
cat("LRT p-value model penuh:", signif(anova(m0, m1)$`Pr(>Chi)`[2], 4), "\n")
cat("Pseudo R2 McFadden    :",
    round(1 - as.numeric(logLik(m1)) / as.numeric(logLik(m0)), 4), "\n")
cat("Akurasi klasifikasi   :", round(mean(pred == dat[[RESP_MN]]), 4), "\n\n")
cat("Lanjut: tulis Bab IV memakai angka di atas, dengan bahasa sendiri.\n")

# =============================================================================
# CATATAN UNTUK KELOMPOK
# -----------------------------------------------------------------------------
# 1. Ganti RESP_MN / RESP_CNT / prediktor sesuai tema kelompok (dataset.md §6).
# 2. Cocokkan SEMUA kode dan label dengan codebook CDC sebelum final.
#    Sebagian kode (mis. EDUCA, EMPLOY1, _INCOMG1) berbeda antar tahun.
# 3. Bila kategori respons sangat jarang, gabungkan di sini dan tulis alasannya.
# 4. Model ordinal (polr) menyimpulkan asumsi odds proporsional; bandingkan nilainya
#    dengan multinomial, lalu jelaskan alasan memilih salah satunya.
# 5. Independensi asumsi bisa dilanggar oleh desain survei; bagian bobot survei
#    (bagian 6) adalah analisis sensitivitas untuk itu.
# 6. Jangan menempel hasil ini langsung ke laporan - pahami dulu, lalu tulis
#    dengan kalimat sendiri (aturan sprint.md).
# =============================================================================
