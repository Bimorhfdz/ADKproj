# tutorial.md — Analisis BRFSS 2023 di R (VSCode + Claude CLI)

Baca dulu `dataset.md` (data, variabel) dan `sprint.md` (aturan dan jadwal).
Nama variabel di bawah adalah contoh. Sesuaikan dengan codebook dan tema kelompok.

> **Catatan untuk project ini:** contoh di bawah memakai beberapa skrip
> (`01_clean.R`, `02_eda.R`, ...) sebagai materi ajar. Di project ini seluruh
> analisisnya digabung dalam **satu** skrip `R/analisis_kategorik.R` (dosen
> mewajibkan syntax berupa berkas `.R` terpisah agar bisa direproduksi, dan
> kelompok meminta satu file agar mudah dijalankan). Skrip punya dua mode:
> `MODE <- "full"` (pipeline utuh dari XPT) dan `MODE <- "nb"` (hanya evaluasi
> binomial negatif dari data bersih, ±70 detik).

## 1. Setup
1. Pasang R (https://cran.r-project.org) dan VSCode.
2. Di VSCode pasang ekstensi **R** (REditorSupport). Di R console jalankan: `install.packages("languageserver")`.
3. Pasang paket:
```r
install.packages(c("haven","dplyr","tidyr","ggplot2","nnet","MASS","pscl",
                   "car","broom","survey","janitor","knitr","lmtest","vcd"))
```
4. Buat struktur folder seperti di `sprint.md`, lalu buka folder itu di VSCode. Set `set.seed(...)` di awal bila ada proses acak.

> Paket di atas sebenarnya **tidak perlu diinstal manual** untuk project ini:
> `R/analisis_kategorik.R` mengecek sendiri dan mengunduh paket yang kurang
> saat dijalankan. Perintah manual di atas hanya mempercepat.

## 1B. Menjalankan di RStudio

Untuk project ini, RStudio adalah cara paling praktis:

1. Buka `R/analisis_kategorik.R` (File → Open File).
2. Cek `MODE` di baris 33:
   - `MODE <- "full"` → seluruh pipeline (± 30–45 menit).
   - `MODE <- "nb"` → hanya evaluasi binomial negatif (± 70 detik).
3. Klik **Source** (atau `Source("R/analisis_kategorik.R")` di console).

Yang perlu diketahui:

- **Sesi RStudio tidak ikut tertutup** setelah mode `"nb"` selesai. Skrip hanya
  memanggil `quit()` kalau dijalankan non-interaktif (`Rscript`).
- **Hasilnya bukan variabel di panel Environment.** Semua keluaran ditulis ke
  `output/tables/*.csv` dan `output/figures/*.png`. Untuk melihat isinya dari
  RStudio: `file.edit("output/tables/tab04c_uji_overdispersi_nb.csv")`.
- **Folder project terdeteksi otomatis** (skrip mencari `sprint.md`), jadi
  jalan walau RStudio dibuka dari folder lain.
- **Kalau terlihat "hang" di awal**, itu `read_xpt` sedang membaca XPT 1,2 GB.
  Jangan klik Stop — tunggu. Butuh RAM 8 GB, tapi butuh waktu.
- Kalau RAM terbatas dan tidak mau menunggu pipeline penuh, jalankan **per
  bagian**: letakkan kursor di dalam satu bagian, lalu `Ctrl+Enter`.
## 2. Baca data (hanya kolom yang dipakai)
```r
# R/01_clean.R
library(haven); library(dplyr)

vars <- c("GENHLTH","MENTHLTH","_AGEG5YR","SEXVAR","EDUCA","_SMOKER3",
          "_BMI5CAT","_LLCPWT","_STSTR","_PSU")   # sesuaikan
raw <- read_xpt("data/raw/LLCP2023.XPT", col_select = all_of(vars))
```
Nama berawalan garis bawah sering bermasalah di R. Ganti nama:
```r
names(raw) <- sub("^_", "", names(raw))   # AGEG5YR, SMOKER3, LLCPWT, ...
```
> `sub("^_", "", ...)` aman karena mengganti **nama**, bukan posisi kolom.
> Yang berbahaya adalah `names(d) <- c(...)` — lihat catatan jebakan di bagian 6.

## 3. Pembersihan
```r
dat <- raw %>%
  mutate(
    # contoh respons multinomial: GENHLTH (1-5), 7/9 -> NA
    GENHLTH = ifelse(GENHLTH %in% 1:5, GENHLTH, NA),
    GENHLTH = factor(GENHLTH, levels = 1:5,
              labels = c("Sangat baik","Baik","Cukup","Buruk","Sangat buruk")),
    # contoh respons cacahan: MENTHLTH, 88 -> 0, 77/99 -> NA
    MENTHLTH = case_when(MENTHLTH == 88 ~ 0,
                         MENTHLTH %in% 1:30 ~ as.numeric(MENTHLTH),
                         TRUE ~ NA_real_),
    SEXVAR = factor(SEXVAR, levels = 1:2, labels = c("Laki-laki","Perempuan"))
    # lakukan hal yang sama untuk prediktor lain (cek kode di codebook)
  ) %>%
  filter(complete.cases(GENHLTH, AGEG5YR, SEXVAR, EDUCA))

nrow(raw); nrow(dat)   # laporkan jumlah sebelum dan sesudah
saveRDS(dat, "data/clean/dat_clean.rds")
```
Jika kategori terlalu jarang (mis. "Sangat buruk"), gabungkan dan jelaskan alasannya di laporan.

## 4. Eksplorasi
```r
library(ggplot2); library(janitor)
dat %>% tabyl(GENHLTH) %>% adorn_pct_formatting()
dat %>% tabyl(SEXVAR, GENHLTH) %>% adorn_percentages("row")
chisq.test(table(dat$SEXVAR, dat$GENHLTH))$expected   # cek frekuensi harapan
ggplot(dat, aes(GENHLTH, fill = SEXVAR)) + geom_bar(position = "dodge")
```
Untuk respons cacahan: `summary(dat$MENTHLTH)`, `mean` vs `var` (indikasi overdispersi), histogram, dan proporsi nol.

## 5A. Regresi logistik multinomial
```r
library(nnet)
dat$GENHLTH <- relevel(dat$GENHLTH, ref = "Baik")        # tentukan kategori acuan + alasannya
m0 <- multinom(GENHLTH ~ 1, data = dat, trace = FALSE)
m1 <- multinom(GENHLTH ~ AGEG5YR + SEXVAR + EDUCA, data = dat,
               trace = FALSE, maxit = 300)

# Uji keseluruhan model (LRT) dan AIC
anova(m0, m1)
AIC(m0, m1)

# Koefisien -> relative risk ratio (RRR) + CI 95%
s  <- summary(m1)
z  <- s$coefficients / s$standard.errors
p  <- 2 * (1 - pnorm(abs(z)))
rrr <- exp(coef(m1))
ci_l <- exp(coef(m1) - 1.96 * s$standard.errors)
ci_u <- exp(coef(m1) + 1.96 * s$standard.errors)

# Uji per prediktor
car::Anova(m1, type = "II")

# Kecocokan: akurasi dan McFadden pseudo R2
pred <- predict(m1, type = "class")
mean(pred == dat$GENHLTH)
1 - as.numeric(logLik(m1)) / as.numeric(logLik(m0))
```
Asumsi yang harus dibahas: independensi pengamatan (survei kompleks), IIA (opsional), multikolinearitas (`car::vif` pada model pembanding), dan kecukupan data per kategori.
Jika datanya ordinal dan asumsi odds proporsional masuk akal, bandingkan dengan model ordinal (`MASS::polr`), lalu jelaskan kenapa memilih multinomial.

## 5B. Regresi binomial negatif (respons cacahan)
```r
library(MASS); library(pscl); library(lmtest)

pois <- glm(MENTHLTH ~ AGEG5YR + SEXVAR + EDUCA, family = poisson, data = dat)
nb   <- glm.nb(MENTHLTH ~ AGEG5YR + SEXVAR + EDUCA, data = dat)

# Cek overdispersi: rasio deviance/df Poisson jauh > 1
deviance(pois) / df.residual(pois)

# Poisson vs NB (LRT, perhatikan batas parameter)
lrtest(pois, nb)
AIC(pois, nb)

# IRR + CI 95%
exp(cbind(IRR = coef(nb), confint.default(nb)))

# Banyak nol -> bandingkan zero-inflated / hurdle
zinb <- zeroinfl(MENTHLTH ~ AGEG5YR + SEXVAR + EDUCA | AGEG5YR,
                 data = dat, dist = "negbin")
vuong(nb, zinb)
AIC(nb, zinb)
```
Catatan penting untuk laporan: `MENTHLTH` dibatasi 0–30 (bukan cacahan tak terbatas). Ini keterbatasan yang harus dibahas.
Dengan 400 ribu lebih baris, hampir semua p-value signifikan. Fokus pada ukuran efek (RRR/IRR + CI) dan makna praktisnya.
Jika `glm.nb` atau `zeroinfl` lambat, jalankan pada sampel acak (`dplyr::slice_sample(dat, n = 50000)`) dan jelaskan di metodologi.

## 6. Bobot survei (analisis sensitivitas)
Model utama boleh tanpa bobot (nyatakan alasannya). Sebagai pembanding:
```r
library(survey)
# WAJIB untuk BRFSS 2023 — tanpa ini, survey berhenti dengan
# "Stratum (xxxx) has only one PSU at stage 1".
# Alasannya: _PSU = Annual Sequence Number (unik per state), tiap stratum hanya
# berisi satu state, sehingga 101 dari 2.146 stratum hanya punya 1 PSU.
# "certainty" = PSU tunggal dianggap pasti, tidak menambah variance.
options(survey.lonely.psu = "certainty")

des <- svydesign(ids = ~PSU, strata = ~STSTR, weights = ~LLCPWT,
                 data = dat, nest = TRUE)
svyglm(MENTHLTH ~ AGEG5YR + SEXVAR + EDUCA, design = des, family = quasipoisson)
```
Bandingkan arah dan besar efeknya dengan model tanpa bobot. Baca panduan bobot CDC (link di `dataset.md`).

> **Dua jebakan `read_xpt` yang sudah pernah menimpa proyek ini:**
> 1. `col_select` **tidak** mengubah urutan kolom — hasilnya tetap urutan file di
>    dalam XPT. Kalau mau menama kolom ulang berdasarkan posisi, hasilnya
>    bergeser dan analisisnya jadi bohong tanpa error. Selalu cek `names(d)`
>    dulu, lalu pilih kolom secara eksplisit: `d[, c("GENHLTH", "STSTR", ...)]`.
> 2. `svydesign` di BRFSS 2023 butuh `options(survey.lonely.psu = "certainty")`
>    seperti di atas. Tanpa itu, bagian 6 gagal di tengah jalan.
>
> Karena file XPT-nya 1,2 GB, `read_xpt` butuh waktu beberapa menit dan RAM
> besar. Kalau R kehabisan memori, baca kolom yang paling diperlukan saja.

## 7. Menyimpan hasil
```r
dir.create("output/tables", recursive = TRUE, showWarnings = FALSE)
write.csv(broom::tidy(nb, exponentiate = TRUE, conf.int = TRUE),
          "output/tables/irr_nb.csv", row.names = FALSE)
ggsave("output/figures/gambar1.png", width = 7, height = 4.5, dpi = 300)
```
Simpan `sessionInfo()` untuk lampiran reprodusibilitas.

## 8. Cara memakai Claude CLI
Jalankan `claude` dari folder project, lalu beri prompt satu per satu. Contoh:

**Awal sesi**
> Baca sprint.md, tutorial.md, dan dataset.md. Patuhi aturan Claude CLI di sprint.md. Tema kelompok kami: [TEMA]. Jangan mulai analisis dulu. Rangkum rencananya dan tanyakan hal yang belum jelas.

**Pembersihan**
> Buat R/01_clean.R untuk membaca LLCP2023.XPT dari data/raw, memilih variabel [DAFTAR], mengubah kode tidak tahu/menolak menjadi NA sesuai codebook yang saya tempel di bawah, dan menyimpan hasil ke data/clean. Cetak jumlah baris sebelum dan sesudah serta persentase NA per variabel.

**EDA**
> Buat R/02_eda.R: tabel frekuensi, tabel kontingensi respons x tiap prediktor, uji chi-square dengan pengecekan frekuensi harapan, dan grafik batang yang informatif. Simpan ke output/. Jelaskan arti setiap output dalam bahasa sederhana.

**Model**
> Buat R/03_model.R untuk regresi multinomial dan/atau binomial negatif dengan variabel [..]. Sertakan LRT, AIC, RRR/IRR + CI 95%, dan pemeriksaan asumsi. Jalankan, lalu jelaskan hasilnya poin demi poin supaya saya bisa menulis interpretasi dengan kata-kata sendiri.

**Penulisan (sesuai aturan dosen)**
> Jangan tulis paragraf laporan. Beri saya kerangka poin untuk Bab IV bagian [..] berdasarkan output yang sudah dijalankan. Saya yang menulisnya.

**Verifikasi**
> Periksa kode R/ dan output/ untuk error logika (kode referensi, arah koefisien, penanganan NA) dan beri tahu saya tanpa mengubah file.

Tips: jalankan kode sendiri di VSCode (Ctrl+Enter), jangan percaya output tanpa dicek, dan catat keputusan di bagian akhir `sprint.md`.

## 9. Pustaka acuan (untuk dicari dan diverifikasi sendiri, jangan dikutip tanpa dibaca)
- Agresti, A. *Categorical Data Analysis* (bab regresi logistik multinomial, model cacahan)
- Hosmer, Lemeshow & Sturdivant, *Applied Logistic Regression*
- Hilbe, J. *Negative Binomial Regression*
- Minimal 5 artikel jurnal yang memakai BRFSS atau metode serupa; cari lewat Google Scholar dan baca sebelum disitasi.
