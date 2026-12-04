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

# MODE = "full" : seluruh pipeline (baca XPT 1,2 GB -> ~30-45 menit)
# MODE = "nb"   : HANYA evaluasi binomial negatif dari data/clean/dat_clean.rds
#                 (~70 detik; dipakai untuk cek cepat bagian 4.2)
MODE <- "full"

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

# sessionInfo ditulis ke berkas tanpa menelan output console.
# tryCatch/finally dipakai supaya sink-nya PASTI ditutup, termasuk kalau
# print(sessionInfo()) gagal di tengah jalan -- kalau tidak, seluruh output
# console RStudio ikut masuk ke file dan console terlihat "kosong".
tulis_session_info <- function(berkas = "output/sessionInfo.txt") {
  tryCatch({
    sink(berkas)
    print(sessionInfo())
  }, finally = sink())
}

# ===================== 0.3. Fungsi evaluasi binomial negatif ================
# CI koefisien dihitung MANUAL dari vcov (Wald), bukan lewat confint().
# Alasan: MASS::confint.glm memakai PROFILE LIKELIHOOD -- untuk tiap
# koefisien model harus difit ulang berkali-kali. Pada 371.923 baris dengan
# 20 parameter, proses ini berjalan > 2 menit (belum selesai) per model.
# Wald dari vcov memberi hasil yang sama persis untuk model besar, dan
# memang pendekatan standar pada sampel besar.
wald_ci <- function(model, level = 0.95) {
  b  <- coef(model)
  se <- sqrt(diag(vcov(model)))
  z  <- qnorm(1 - (1 - level) / 2)
  data.frame(
    term        = names(b),
    estimate    = exp(b),
    # SE di skala LOG (bukan skala IRR) --- estimate/conf.* sudah di-exponent.
    # Namanya sengaja diberi suffix _log supaya tidak salah dibaca.
    std.error_log = se,
    statistic   = b / se,
    p.value     = 2 * pnorm(-abs(b / se)),
    conf.low    = exp(b - z * se),
    conf.high   = exp(b + z * se),
    row.names   = NULL
  )
}

# Satu implementasi dipakai oleh dua jalur:
#   - MODE = "nb"   -> jalur cepat, hanya memanggil fungsi ini
#   - MODE = "full" -> dipanggil dari bagian 4.2 skrip utama
evaluasi_nb <- function(dat, pred_ada, RESP_CNT, max_rows = MAX_ROWS_MODEL) {

  d_nb <- dat
  if (!is.null(max_rows) && nrow(d_nb) > max_rows) {
    # Benih di-set DI DALAM fungsi, bukan hanya di awal skrip. Kalau andalanya
    # RNG global, subsampel 50.000 baris akan berbeda antara MODE "full" dan
    # MODE "nb" (karena urutan pemanggilan berbeda) -- padahal keduanya harus
    # menghasilkan angka yang sama supaya bisa saling dicek.
    set.seed(20261206)
    d_nb <- slice_sample(d_nb, n = max_rows)
    cat("\n[CATATAN] Model cacahan dijalankan pada sampel acak",
        format(nrow(d_nb), big.mark = ","), "baris demi efisiensi.\n")
  }

  f_cnt <- reformulate(pred_ada, response = RESP_CNT)
  cat("\n--- Poisson vs Binomial Negatif ---\n")
  pois <- glm(f_cnt, family = poisson, data = d_nb)
  nb   <- glm.nb(f_cnt, data = d_nb)

  # Dispersi overdispersi harus pakai residu PEARSON. Untuk poisson, residu
  # default glm adalah residu DEVIANCE, bukan Pearson -- memakai residu
  # default akan menghasilkan angka yang terlalu kecil (1,7 vs 15,6).
  disp_pois <- sum(residuals(pois, type = "pearson")^2) / df.residual(pois)
  disp_nb   <- sum(residuals(nb,   type = "pearson")^2) / df.residual(nb)
  cat("Deviance/df Poisson      :", round(deviance(pois) / df.residual(pois), 3),
      "(>1 berarti overdispersi)\n")
  cat("Dispersi Pearson Poisson :", round(disp_pois, 3), "\n")
  cat("Dispersi Pearson NB      :", round(disp_nb, 3), "\n")

  cat("\nLRT Poisson vs NB:\n")
  lrt_cnt <- lrtest(pois, nb)
  print(lrt_cnt)
  cat("\nAIC:\n")
  print(AIC(pois, nb))
  cat("Theta (parameter overdispersi NB):", round(nb$theta, 4), "\n")

  write.csv(wald_ci(nb),
            "output/tables/tab04_irr_binomial_negatif.csv", row.names = FALSE)

  # --- Theta + CI 95% lewat profile likelihood ------------------------------
  # Profile likelihood(theta) maximized dengan theta DIKUNCI. Cara: family
  # MASS::negative.binomial(theta) mengunci theta. (glm.nb(init.theta=) TIDAK
  # mengunci theta -- theta tetap diestimasi, jadi kurvanya datar dan CI
  # tidak bisa dihitung dari situ.)
  cat("\n--- Theta + CI 95% (profile likelihood) ---\n")
  # Profil dihitung pada data YANG SAMA dengan model (d_nb, 50.000 baris),
  # bukan subsampel terpisah: kalau profilnya dihitung pada data lain,
  # ln-likelihood maksimumnya tidak sebanding dengan ln-likelihood model,
  # sehingga batas CI-nya tidak valid.
  ll_fixed <- function(theta) {
    fam <- try(MASS::negative.binomial(theta = theta), silent = TRUE)
    if (inherits(fam, "try-error")) return(NA_real_)
    m <- try(glm(f_cnt, family = fam, data = d_nb), silent = TRUE)
    if (inherits(m, "try-error")) return(NA_real_)
    as.numeric(logLik(m))
  }
  th0   <- nb$theta
  ll_max <- as.numeric(logLik(nb))
  cut_ll <- ll_max - 0.5 * qchisq(0.95, 1)   # cutoff chi2 1 df = 1,92
  # Batas CI dicari sebagai akar ll(theta) - cut_ll = 0 di kedua sisi
  # estimasi. Versi lama memakai grid kasar dan mengambil titik UJUNG grid
  # ("below[1]" dan "rev(below)[1]"), sehingga hasilnya bukan interval
  # likelihood melainkan sekadar rentang grid.
  cari_akar <- function(lo, hi) {
    r <- try(uniroot(function(th) ll_fixed(th) - cut_ll,
                     lower = lo, upper = hi, tol = 1e-4), silent = TRUE)
    if (inherits(r, "try-error")) return(NA_real_)
    r$root
  }
  theta_lo <- cari_akar(th0 * 0.2, th0)
  theta_hi <- cari_akar(th0, th0 * 5)
  cat("Profil pada", nrow(d_nb), "baris (data yang sama dengan model)\n")
  cat("Theta NB               :", round(th0, 4), "\n")
  cat("CI 95% theta (profile) :", round(theta_lo, 4), "-", round(theta_hi, 4), "\n")

  # lrtest mengembalikan kolom langsung, bukan matriks "statistic"
  lrt_chisq <- lrt_cnt$Chisq[2]
  lrt_df    <- lrt_cnt$Df[2]
  lrt_p     <- lrt_cnt$`Pr(>Chisq)`[2]

  # --- IRR binomial negatif pada DATA PENUH ---------------------------------
  # IRR di tab04 berasal dari sub-sampel 50.000 baris. Untuk Bab IV dipakai
  # estimasi data penuh supaya tidak bergantung pada sub-sampel.
  cat("\n--- IRR Binomial Negatif (data penuh) ---\n")
  nb_full <- glm.nb(f_cnt, data = dat)
  disp_nb_full <- sum(residuals(nb_full, type = "pearson")^2) / df.residual(nb_full)
  cat("Theta NB data penuh      :", round(nb_full$theta, 4), "\n")
  cat("Pearson dispersi NB penuh:", round(disp_nb_full, 3), "\n")
  cat("AIC NB data penuh        :", round(AIC(nb_full), 2), "\n")

  # Angka data penuh ikut ditulis ke tab04c (bukan hanya dicetak ke konsol),
  # supaya tabel "Data penuh" di laporan bisa diverifikasi dari berkas CSV.
  write.csv(data.frame(
    Besaran = c("Pearson dispersi Poisson", "Pearson dispersi NB",
                "Theta NB", "CI bawah theta (95%)", "CI atas theta (95%)",
                "Statistik LRT (chi2)", "df LRT", "p-value LRT",
                "AIC Poisson", "AIC NB", "logLik NB",
                "jumlah baris model (sampel acak)",
                "jumlah baris data penuh",
                "Theta NB (data penuh)", "Pearson dispersi NB (data penuh)",
                "AIC NB (data penuh)", "logLik NB (data penuh)"),
    Nilai  = c(round(disp_pois, 3), round(disp_nb, 3), round(th0, 4),
               round(theta_lo, 4), round(theta_hi, 4),
               round(lrt_chisq, 3), lrt_df, lrt_p,
               round(AIC(pois), 2), round(AIC(nb), 2),
               round(as.numeric(logLik(nb)), 3),
               nrow(d_nb), nrow(dat),
               round(nb_full$theta, 4), round(disp_nb_full, 3),
               round(AIC(nb_full), 2),
               round(as.numeric(logLik(nb_full)), 3)),
    stringsAsFactors = FALSE),
    "output/tables/tab04c_uji_overdispersi_nb.csv", row.names = FALSE)

  tab_irr <- wald_ci(nb_full)
  tab_irr <- tab_irr[tab_irr$term != "(Intercept)", ]
  tab_irr$signif_0_05 <- ifelse(tab_irr$p.value < 0.05, "ya", "tidak")
  tab_irr$CI_95_teks <- sprintf("%.3f - %.3f", tab_irr$conf.low, tab_irr$conf.high)
  write.csv(tab_irr, "output/tables/tab04b_irr_nb_data_penuh.csv", row.names = FALSE)
  print(tab_irr[, c("term", "estimate", "CI_95_teks", "p.value", "signif_0_05")],
        digits = 4)
  if (!all(tab_irr$conf.low <= tab_irr$estimate &
           tab_irr$estimate <= tab_irr$conf.high)) {
    stop("PERINGATAN: CI tidak membungkus IRR pada tab04b.")
  }

  # --- Goodness-of-fit: observasi vs harapan (desil prediksi) ----------------
  cat("\n--- Observasi vs harapan (desil prediksi, data penuh) ---\n")
  d_fit <- dat
  d_fit$.mu <- fitted(nb_full)
  d_fit$.y  <- d_fit[[RESP_CNT]]
  d_fit$.dec <- cut(d_fit$.mu, quantile(d_fit$.mu, seq(0, 1, 0.1), na.rm = TRUE),
                    include.lowest = TRUE, labels = FALSE)
  gof <- d_fit %>% group_by(.dec) %>%
    summarise(n = n(), obs = sum(.y), exp = sum(.mu),
              mean_obs = mean(.y), mean_exp = mean(.mu), .groups = "drop")
  gof$selisih <- gof$obs - gof$exp
  gof$rasio   <- round(gof$obs / gof$exp, 4)
  gof$persen_obs <- round(100 * gof$obs / sum(gof$obs), 2)
  print(as.data.frame(gof), digits = 4)
  write.csv(as.data.frame(gof), "output/tables/tab09_gof_nb.csv", row.names = FALSE)

  # --- Struktur nol ----------------------------------------------------------
  cat("\n--- Struktur nol ---\n")
  obs_zero <- mean(d_fit$.y == 0)
  # P(Y=0) implisit NB dengan theta: (theta / (theta + mu))^theta
  p0_nb <- (nb_full$theta / (nb_full$theta + d_fit$.mu))^nb_full$theta
  pred_zero_nb <- mean(p0_nb)
  cat("Proporsi nol observasi      :", round(100 * obs_zero, 2), "%\n")
  cat("Proporsi nol prediksi (NB)  :", round(100 * pred_zero_nb, 2), "%\n")
  cat("Selisih                     :",
      round(100 * (pred_zero_nb - obs_zero), 2), "pp\n\n")
  rentang_nol <- sapply(pred_ada, function(v) {
    t0 <- tapply(d_fit$.y == 0, d_fit[[v]], mean) * 100
    sprintf("%s: %.2f%%-%.2f%%", v, min(t0), max(t0))
  })
  cat("Proporsi nol observasi menurut prediktor:\n  ",
      paste(rentang_nol, collapse = "\n  "), "\n\n")
  write.csv(data.frame(
    Besaran = c("Proporsi nol observasi (%)", "Proporsi nol prediksi NB (%)",
                "Selisih (pp)", "Rentang proporsi nol observasi per prediktor"),
    Nilai  = c(round(100 * obs_zero, 2), round(100 * pred_zero_nb, 2),
               round(100 * (pred_zero_nb - obs_zero), 2),
               paste(rentang_nol, collapse = "; ")),
    stringsAsFactors = FALSE),
    "output/tables/tab10_struktur_nol_nb.csv", row.names = FALSE)

  # --- NB vs Zero-Inflated NB (data yang sama) -------------------------------
  cat("\n--- Perbandingan NB vs Zero-Inflated NB ---\n")
  # Vuong hanya sah bila kedua model difit pada DATA YANG SAMA, jadi NB
  # di sini sudah difit pada d_nb yang sama dengan ZINB.
  # bagian "|" = model bagian nol (struktur peluang mengalami nol)
  rhs <- paste(pred_ada, collapse = " + ")
  f_zero <- as.formula(paste(RESP_CNT, "~", rhs, "|", pred_ada[1]))
  zinb <- try(zeroinfl(f_zero, dist = "negbin", data = d_nb), silent = TRUE)
  if (!inherits(zinb, "try-error")) {
    print(vuong(nb, zinb))
    print(AIC(nb, zinb))
    # Dua kolom terpisah: deviance/df dan dispersi Pearson adalah BEDA
    # statistik dan sebelumnya tercampur dalam satu kolom "Deviance_df" --
    # sehingga angka untuk NB (0,76) sebenarnya Pearson, bukan deviance/df.
    # Deviance tidak terdefinisi untuk objek zeroinfl, jadi ZINB = NA di
    # kolom deviance, sementara Pearson-nya tetap bisa dihitung.
    write.csv(data.frame(
      Model = c("Poisson", "Binomial Negatif", "Zero-Inflated NB"),
      Deviance_df = c(round(deviance(pois) / df.residual(pois), 3),
                      round(deviance(nb) / df.residual(nb), 3), NA),
      Pearson_disp = c(round(disp_pois, 3),
                       round(disp_nb, 3),
                       round(sum(residuals(zinb, type = "pearson")^2) /
                             df.residual(zinb), 3)),
      Theta = c(NA, round(nb$theta, 4), round(zinb$theta, 4)),
      AIC = c(round(AIC(pois), 2), round(AIC(nb), 2), round(AIC(zinb), 2)),
      logLik = c(round(as.numeric(logLik(pois)), 2),
                 round(as.numeric(logLik(nb)), 2),
                 round(as.numeric(logLik(zinb)), 2)),
      stringsAsFactors = FALSE),
      "output/tables/tab04d_perbandingan_model_cacahan.csv", row.names = FALSE)
  } else {
    cat("zeroinfl gagal dijalankan (turunkan MAX_ROWS_MODEL):\n", zinb, "\n")
  }

  invisible(list(nb = nb, nb_full = nb_full, theta = th0,
                 theta_ci = c(theta_lo, theta_hi)))
}

# ============ JALUR CEPAT: MODE = "nb" (hanya binomial negatif) =============
if (MODE == "nb") {
  RDS <- "data/clean/dat_clean.rds"
  if (!file.exists(RDS)) {
    stop("Mode 'nb' butuh ", RDS, ". Jalankan sekali dengan MODE = \"full\"\n",
         "atau Source skrip ini di RStudio sampai bagian 2 selesai.", call. = FALSE)
  }
  dat <- readRDS(RDS)
  cat("Mode cepat: memuat", RDS, "-", nrow(dat), "baris\n\n")

  pred_nb <- PREDICTOR[PREDICTOR %in% names(dat)]
  pred_nb <- pred_nb[sapply(pred_nb, function(v) !all(is.na(dat[[v]])))]
  cat("Prediktor:", paste(pred_nb, collapse = " + "), "\n")

  set.seed(20261206)
  hasil_nb <- evaluasi_nb(dat, pred_nb, RESP_CNT)

  cat("\n== RINGKASAN NB (mode cepat) ==\n")
  cat("n data penuh            :", nrow(dat), "\n")
  cat("Theta NB                :", round(hasil_nb$theta, 4), "\n")
  cat("CI 95% theta (profile)  :", round(hasil_nb$theta_ci[1], 4), "-",
      round(hasil_nb$theta_ci[2], 4), "\n")
  cat("Selesai.\n")

  # sessionInfo ditulis juga di mode cepat, supaya lampiran reproducibility
  # selalu cocok dengan tabel yang baru saja dibuat.
  tulis_session_info()

  # Di RStudio, quit() akan MENUTUP sesi R. Jadi hanya dipanggil kalau skrip
  # dijalankan non-interaktif (Rscript / R CMD BATCH). Kalau interaktif,
  # skrip berhenti di sini dan sesi RStudio tetap hidup supaya hasilnya bisa
  # langsung dilihat di console.
  if (!interactive()) quit(save = "no", status = 0)
}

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
  "_SMOKER3", "_BMI5CAT",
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

    # ---- AGEG5YR: 1-13 (kelompok 5 tahun), 13 = 80+, 14 (tidak tahu) -> NA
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

    # ---- SMOKER3: 1-4, kode 9 (tidak tahu/menolak) -> NA
    # Codebook BRFSS 2023: 1 smokes every day, 2 smokes some days,
    # 3 former smoker, 4 never smoked.
    SMOKER3 = ifelse(SMOKER3 %in% 1:4, SMOKER3, NA_real_),
    SMOKER3 = factor(SMOKER3, levels = 1:4,
                     labels = c("Setiap hari", "Sebagian hari",
                                "Dulu smokes", "Tidak pernah smokes")),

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
# CATATAN: adorn_percentages() mengharapkan tabel dalam format PANJANG
# (satu baris per kombinasi, dengan kolom Freq). Kalau diberi data.frame
# lebar hasil as.data.frame.matrix(tabel), hasilnya rusak: kolom isinya
# berubah jadi "1" dan label baris hilang. Karena itu proporsi baris dihitung
# sendiri dengan prop.table(tabel, 1), lalu ditulis sebagai tabel lebar
# dengan label respons sebagai kolom pertama.
for (v in pred_ada) {
  tb <- table(dat[[RESP_MN]], dat[[v]])
  prop_baris <- prop.table(tb, 1)          # proporsi baris (total tiap baris = 1)

  ktab_pct <- data.frame(Respons = rownames(tb), stringsAsFactors = FALSE)
  for (cn in colnames(tb)) {
    ktab_pct[[cn]] <- round(prop_baris[, cn] * 100, 2)
  }

  cat("\n--- Kontingensi", RESP_MN, "x", v, "(proporsi baris, %) ---\n")
  print(ktab_pct)
  write.csv(ktab_pct,
            file.path("output/tables", paste0("tab02_kontingensi_", v, ".csv")),
            row.names = FALSE)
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

  # --- 3.4b Distribusi lengkap + deteksi "heaping" ---------------------------
  # MENTHLTH ditanyakan sebagai "dalam 30 hari terakhir, berapa hari kesehatan
  # mental Anda tidak baik?". Responden cenderung membulatkan jawaban ke
  # kelipatan 5 (atau ke jumlah minggu), sehingga distribution tidak merata:
  # ada puncak di 0, 5, 10, 15, 20, 25, 30 dan celah di antaranya. Heaping
  # inilah SEBAGIAN penyebab overdispersi, jadi harus didokumentasikan --
  # histogram saja tidak cukup untuk menjelaskan.
  tb_cnt <- table(v)
  prop_cnt <- 100 * as.numeric(tb_cnt) / sum(tb_cnt)
  kelipatan5 <- as.integer(names(tb_cnt)) %% 5 == 0

  tab_cnt <- data.frame(
    Nilai   = as.integer(names(tb_cnt)),
    Frekuensi = as.integer(tb_cnt),
    Persen  = round(prop_cnt, 3),
    Kelipatan_5 = kelipatan5,
    stringsAsFactors = FALSE)

  cat("\n--- Distribusi lengkap", RESP_CNT, "---\n")
  print(tab_cnt, row.names = FALSE)

  n_k5  <- sum(tb_cnt[kelipatan5])
  n_non <- sum(tb_cnt[!kelipatan5])
  cat("\nProporsi pada kelipatan 5      :",
      round(100 * n_k5 / sum(tb_cnt), 2), "% (n =", n_k5, ")\n")
  cat("Proporsi pada bukan kelipatan 5 :",
      round(100 * n_non / sum(tb_cnt), 2), "% (n =", n_non, ")\n")

  write.csv(tab_cnt, "output/tables/tab01b_distribusi_cacahan.csv",
            row.names = FALSE)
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

if (RESP_CNT %in% names(dat)) {
  hasil_nb <- evaluasi_nb(dat, pred_ada, RESP_CNT)
}

# ======================= 5. MODEL UTAMA (MULTINOMIAL) =======================

cat("\n\n== 5. REGRESI LOGISTIK MULTINOMIAL ==\n\n")

urutan_ordinal <- levels(dat[[RESP_MN]])   # urutan asli, mis. Sangat baik -> Sangat buruk
dat[[RESP_MN]] <- relevel(factor(dat[[RESP_MN]]), ref = REF_LEVEL)
cat("Kategori acuan:", REF_LEVEL, "\n\n")

f_mn <- reformulate(pred_ada, response = RESP_MN)

# --- Respons untuk model ordinal (polr) -----------------------------------
# MASS::polr membaca levels(y) sebagai SKALA ORDINAL KUMULATIF: level pertama
# dianggap paling rendah dan seterusnya. Relevel di atas memindahkan "Baik"
# ke posisi pertama, sehingga skala polr jadi terbalik ("Baik" dianggap lebih
# rendah dari "Sangat baik") dan koefisiennya tidak bermakna. Jadi polr
# memakai respons dengan urutan ASLI (Sangat baik -> Sangat buruk),
# sedangkan multinomial tetap memakai "Baik" sebagai kategori acuan.
dat_ord <- dat
dat_ord[[RESP_MN]] <- factor(dat_ord[[RESP_MN]], levels = urutan_ordinal,
                             ordered = TRUE)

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
pol <- try(MASS::polr(f_mn, data = dat_ord, Hess = TRUE), silent = TRUE)
if (!inherits(pol, "try-error")) {
  print(summary(pol))
  cat("AIC polr      :", round(AIC(pol), 2), "\n")
  cat("AIC multinom :", round(AIC(m1), 2), "\n")

  # --- Uji asumsi proportional odds -----------------------------------------
  # Asumsi ordinal: odds antar kategori sebanding pada tiap prediktor, sehingga
  # cukup SATU set koefisien. Kalau asumsi ini benar, model ordinal (polr)
  # adalah model multinomial yang DIBATASI parameternya, sehingga keduanya
  # bisa dibandingkan dengan uji likelihood-ratio.
  #
  # Catatan: logLik polr dan multinom memakai skala likelihood yang sama
  # (keduanya likelihood multinomial atas respons yang sama), jadi selisihnya
  # bisa langsung diuji. Df = selisih jumlah parameter bebas.
  cat("\n--- Uji asumsi proportional odds (LRT: polr vs multinom) ---\n")
  ll_pol  <- as.numeric(logLik(pol))
  ll_mn   <- as.numeric(logLik(m1))
  df_pol  <- attr(logLik(pol), "df")
  df_mn   <- attr(logLik(m1), "df")
  df_diff <- df_mn - df_pol
  stat_po <- 2 * (ll_mn - ll_pol)
  p_po    <- pchisq(stat_po, df = df_diff, lower.tail = FALSE)

  cat("logLik polr     :", round(ll_pol, 3), " (df =", df_pol, ")\n")
  cat("logLik multinom :", round(ll_mn, 3), " (df =", df_mn, ")\n")
  cat("Statistik LRT   :", round(stat_po, 3), " dengan df =", df_diff, "\n")
  cat("p-value         :", format.pval(p_po, digits = 4, eps = 1e-300), "\n")
  # AIC ditulis dengan format() karena cat() bawaan memotong jadi 7 digit
  # signifikan: 1033743,68 menjadi "1033744", sehingga angkanya tampak
  # berbeda dari tabel AIC dan tidak bisa dicocokkan.
  cat("AIC polr        :", format(AIC(pol), nsmall = 2, big.mark = "."), "\n")
  cat("AIC multinom    :", format(AIC(m1), nsmall = 2, big.mark = "."), "\n")

  tab_po <- data.frame(
    Uji = "LRT proportional odds (polr vs multinom)",
    Stat_LRT = round(stat_po, 3), df = df_diff,
    p_value = p_po,
    logLik_polr = round(ll_pol, 3),
    logLik_multinom = round(ll_mn, 3),
    AIC_polr = round(AIC(pol), 2),
    AIC_multinom = round(AIC(m1), 2),
    Kesimpulan = ifelse(p_po < 0.05,
                        "Asumsi proportional odds DILANGGAR -> pakai multinomial",
                        "Asumsi proportional odds tidak dilanggar -> ordinal boleh dipakai"),
    stringsAsFactors = FALSE)
  write.csv(tab_po, "output/tables/tab05b_uji_proportional_odds.csv",
            row.names = FALSE)

  if (p_po < 0.05) {
    cat("\nHASIL: asumsi proportional odds DILANGGAR (p < 0,05).\n")
    cat("-> Model ordinal (polr) TIDAK boleh dipakai; multinomial lebih tepat,\n")
    # Klaim AIC hanya dicetak kalau memang benar (AIC multinom < AIC polr).
    if (AIC(m1) < AIC(pol)) {
      cat("   dan AIC-nya juga lebih kecil (",
          format(AIC(m1), nsmall = 2, big.mark = "."), "<",
          format(AIC(pol), nsmall = 2, big.mark = "."), ").\n")
    } else {
      cat("   sedangkan AIC multinomial (",
          format(AIC(m1), nsmall = 2, big.mark = "."), ") TIDAK lebih kecil\n",
          "   daripada AIC polr (",
          format(AIC(pol), nsmall = 2, big.mark = "."),
          "); dasar pilihan model tetap pelanggaran asumsi.\n")
    }
  } else {
    cat("\nHASIL: asumsi proportional odds TIDAK dilangguark oleh data.\n")
  }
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
  # Catatan desain BRFSS 2023 (dari codebook CDC, hal. Record Identification):
  #   _PSU  = "Primary Sampling Unit (Equal to Annual Sequence Number)", nilainya
  #           unik untuk sebuah state dalam setahun.
  #   _STSTR = "Sample Design Stratification Variable" (gabungan state+geo+densitas).
  # Konsekuensinya: di dalam satu stratum setiap nilai PSU hanya dipakai oleh
  # SATU responden, sehingga 101 dari 2.146 stratum BRFSS ini hanya punya 1 PSU.
  # Tanpa penanganan khusus, survey::svyciprop/svytable berhenti dengan
  # "Stratum (xxxx) has only one PSU at stage 1".
  # Opsi "certainty" = PSU tunggal itu dianggap pasti (tidak menambah variance),
  # dan ini yang sudah diuji berjalan sampai selesai pada LLCP2023.XPT asli.
  options(survey.lonely.psu = "certainty")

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
    f_l <- as.formula(paste0("~ I(`", RESP_MN, "` == \"", l, "\")"))
    # xlogit butuh. Coba xlogit -> logit -> normal, sesuai ketersediaan data.
    ci <- NULL
    for (mth in c("xlogit", "logit", "normal")) {
      ci <- tryCatch(svyciprop(f_l, design = des, method = mth),
                     error = function(e) NULL)
      if (!is.null(ci)) break
    }
    if (is.null(ci)) {
      cat(sprintf("  %-14s CI tidak bisa dihitung (metode xlogit/logit/normal gagal)\n", l))
      ci_tab <- rbind(ci_tab, data.frame(
        Kategori = l, Persen = NA_real_, CI_bawah = NA_real_, CI_atas = NA_real_,
        stringsAsFactors = FALSE))
      next
    }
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

tulis_session_info()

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
# 3. Respons dipakai apa adanya (tanpa penggabungan kategori): frekuensi tiap
#    kategori sudah besar, jadi tidak ada yang perlu digabung demi kestabilan.
#    Kalau kelompok memilih menggabung, ubah di bagian 2 dan tulis alasannya.
# 4. polr (ordinal) mengasumsikan odds proporsional. Bandingkan dengan
#    multinomial, lalu jelaskan alasan memilih salah satunya.
# 5. Multinomial mengasumsikan independensi; desain survei bisa melanggarnya.
#    Bagian 6 (bobot survei) adalah analisis sensitivitas untuk hal itu.
# 6. MENTHLTH dibatasi 0-30 hari, bukan cacahan tak terbatas -> bahas di
#    keterbatasan laporan.
# 7. Dengan >400 ribu baris, hampir semua p-value signifikan. Fokus pada
#    ukuran efek (RRR/IRR + CI) dan makna praktisnya.
# =============================================================================
