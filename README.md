# Proyek Laporan Analisis Data Kategorik — BRFSS 2023

Ringkasan isi folder `ADKproj`: rencana kerja, sumber data, panduan teknis R, dan
skrip analisis yang siap dijalankan.

---

## 1. Isi Folder

| Berkas | Isi |
|---|---|
| `README.md` | Ringkasan seluruh proyek (berkas ini) |
| `dataset.md` | Sumber data, kandidat variabel, aturan data hilang, sitasi CDC |
| `sprint.md` | Jadwal harian, aturan yang tidak boleh dilanggar, checklist analisis & laporan |
| `tutorial.md` | Panduan menjalankan R di VSCode + RStudio, contoh kode tiap tahap |
| `R/analisis_kategorik.R` | **Skrip analisis lengkap (satu berkas), sudah diuji jalan** |
| `laporan/kerangka-laporan.md` | Outline Bab I–V (poin, **bukan** paragraf siap tempel) |

Folder keluaran yang dibuat otomatis saat skrip dijalankan:

```
ADKproj/
├── data/
│   ├── raw/        # LLCP2023.XPT — unduh dari CDC, jangan diubah
│   └── clean/      # dat_clean.rds (hasil pembersihan)
├── R/
│   └── analisis_kategorik.R
├── laporan/
│   └── kerangka-laporan.md   # outline Bab I–V (poin, bukan paragraf)
└── output/
    ├── tables/     # tabel hasil (CSV), siap disisipkan ke laporan
    ├── figures/    # grafik (PNG 300 dpi)
    └── sessionInfo.txt
```

> **Kenapa `data/raw/` tidak ada di repository ini?**
> `LLCP2023.XPT` berukuran sekitar **1,2 GB** (zipnya sekitar 200 MB), dan
> GitHub menolak berkas yang melebihi 100 MB. Karena itu berkas mentah **tidak**
> di-commit (lihat `.gitignore`). Unduh sendiri dari CDC, lalu ekstrak ke
> `data/raw/` sebelum menjalankan skrip:
> https://www.cdc.gov/brfss/annual_data/2023/files/LLCP2023XPT.zip
>
> Karena file-nya besar, **berhati-hati mengunduhnya**: butuh koneksi yang
> stabil dan ruang disk kosong lebih dari 2 GB. Kalau proses unduh terputus,
> ulangi — file yang tidak lengkap akan membuat `read_xpt` gagal.
>
> Folder `data/` dan `output/` sendiri tetap ada di repository (berkas
> `.gitkeep`), supaya struktur proyek langsung terlihat di GitHub. Hasil analisis
> (`.csv` di `output/tables/`, `.png` di `output/figures/`) **boleh** di-commit
> karena ukurannya kecil dan berguna untuk reproduksi.

---

## 2. Ringkasan Proyek

**Tujuan:** laporan analisis data kategorik memakai data nyata BRFSS 2023 (CDC).

**Data:** Behavioral Risk Factor Surveillance System 2023 — survei kesehatan
telepon tahunan, ± 433.000 responden. Diunduh langsung dari CDC (dilarang
salinan Kaggle).

**Sumber data resmi**
- Data: https://www.cdc.gov/brfss/annual_data/2023/files/LLCP2023XPT.zip
- Codebook: https://www.cdc.gov/brfss/annual_data/2023/zip/codebook23_llcp-v2-508.zip
- Bobot survei: https://www.cdc.gov/brfss/annual_data/2023/pdf/Complex-Sampling-Weights-and-Preparing-Module-Data-for-Analysis-2023-508.pdf

**Sitasi (isi lengkap di `dataset.md` §5):**
> Centers for Disease Control and Prevention (2024). *Behavioral Risk Factor
> Surveillance System Survey Data, 2023*. U.S. Department of Health and Human
> Services. https://www.cdc.gov/brfss/annual_data/annual_2023.html

**Deadline:** Minggu, 6 Desember 2026, 23.59 (upload via Eldiru).
Target aman: Sabtu, 5 Desember malam.

---

## 3. Variabel Kandidat (dari `dataset.md` §3 — WAJIB dicek ke codebook)

| Peran | Variabel | Keterangan |
|---|---|---|
| Respons multinomial | `GENHLTH` | Status kesehatan umum, 5 kategori ordinal; kode 7 & 9 → NA |
| Respons multinomial | `_SMOKER3` | Status merokok, 4 kategori |
| Respons multinomial | `_BMI5CAT` | Kategori BMI, 4 kategori |
| Respons cacahan | `MENTHLTH` | Hari kesehatan mental buruk (0–30) |
| Respons cacahan | `PHYSHLTH`, `POORHLTH` | Alternatif respons cacahan |
| Prediktor | `_AGEG5YR`, `SEXVAR`, `EDUCA`, `_INCOMG1`, `EMPLOY1`, `_BMI5CAT`, `_SMOKER3` | Cek multikolinearitas (VIF) |
| Desain survei | `_LLCPWT`, `_STSTR`, `_PSU` | Bobot akhir, strata, PSU |

Kode respons cacahan: `1–30` = jumlah hari, `88` → 0, `77/99` → NA.

> Catatan penting: `MENTHLTH` dibatasi 0–30 hari, jadi **bukan** cacahan
> tak terbatas. Bahas di bagian keterbatasan, dan bandingkan model Poisson,
> binomial negatif, dan zero-inflated/hurdle.

**Sudah diputuskan (lihat `sprint.md` "Catatan keputusan"):**
- [ ] Tema kelompok
- [x] Respons multinomial: `GENHLTH`
- [x] Respons cacahan (pelengkap): `MENTHLTH`
- [x] Prediktor final: `SEXVAR`, `EDUCA`, `AGEG5YR`

---

## 4. Skrip `R/analisis_kategorik.R`

Satu berkas yang menjalankan seluruh pipeline. Sudah diuji jalan sampai
selesai memakai **LLCP2023.XPT asli** (433.323 baris) dari CDC, selain juga
data simulasi untuk uji cepat.

> **Riwayat perbaikan (data asli):** versi pertama **gagal** di bagian 6 pada
> data BRFSS asli — error `Stratum has only one PSU at stage 1`. Penyebabnya
> sudah ditemukan ke codebook CDC: di dalam satu stratum, satu `_PSU` hanya
> memuat **satu** responden, sehingga 101 dari 2.146 stratum hanya punya 1 PSU.
> Perbaikannya `options(survey.lonely.psu = "certainty")` + fallback metode CI
> (`xlogit` → `logit` → `normal`). Bagian 6 **sudah diuji jalan sampai selesai**
> di `LLCP2023.XPT` asli; detailnya di bagian 11.6.

### Isi skrip

| Bagian | Isi |
|---|---|
| 0. Konfigurasi | Respons, kategori acuan, prediktor, batas baris model, `MODE`, `set.seed` |
| 0.1. Deteksi project | otomatis menemukan folder project (aman di RStudio maupun VSCode) |
| 0.2. Paket | `install.packages` otomatis bila paket belum ada |
| 0.3. Fungsi NB | `evaluasi_nb()` — seluruh evaluasi binomial negatif dalam satu fungsi |
| 1. Baca data | `read_xpt` hanya kolom yang dipakai; pencocokan nama variabel (`_NAMA`, `X_NAMA`, `NAMA`) |
| 2. Pembersihan | kode 7/9/77/99 → NA, pelabelan faktor, laporan % data hilang, complete-case, simpan RDS |
| 3. EDA | frekuensi + proporsi, tabel kontingensi, chi-square + cek frekuensi harapan, deskripsi cacahan + cek overdispersi, 3 grafik PNG |
| 4. Asumsi | VIF (multikolinearitas), **Poisson vs binomial negatif**: LRT, AIC, theta + CI profile likelihood, IRR data penuh, goodness-of-fit, struktur nol, NB vs zero-inflated (Vuong) |
| 5. Model utama | regresi logistik multinomial: LRT, AIC, Anova II, **RRR + CI 95%**, pembanding ordinal `polr` + uji proportional odds, akurasi & pseudo-R² |
| 6. Sensitivitas bobot survei | `svydesign` → proporsi berbobot + CI, multinomial berbobot, `svyglm` |
| 7. Output | ringkasan angka untuk Bab IV + `sessionInfo()` |

### Dua mode menjalankan

Variabel `MODE` di bagian atas skrip mengatur berapa lama dan seberapa jauh
pipeline dijalankan:

| MODE | Isi | Waktu |
|---|---|---|
| `"full"` | seluruh pipeline (baca XPT 1,2 GB → pembersihan → EDA → model → bobot survei) | ± 30–45 menit |
| `"nb"` | **hanya** evaluasi binomial negatif, dari `data/clean/dat_clean.rds` | ± 70 detik |

Mode `"nb"` dipakai untuk **cek cepat bagian binomial negatif** tanpa membaca
berkas XPT yang besar. Mode `"full"` **wajib dijalankan sekali dari awal**
agar semua tabel dan grafik ter-*regenerate* dari data mentah — mode `"nb"`
hanya menulis ulang enam tabel NB (`tab04`, `tab04b`, `tab04c`, `tab04d`,
`tab09`, `tab10`) dan `sessionInfo.txt`.

> Mode `"nb"` butuh `data/clean/dat_clean.rds` yang sudah ada. Kalau file-nya
> belum ada, jalankan `MODE <- "full"` lebih dulu satu kali.

### Cara menjalankan

**Di RStudio:**

1. Buka `R/analisis_kategorik.R` (File → Open File).
2. Pastikan `MODE` di baris 33 sesuai kebutuhan:
   - `MODE <- "full"` → seluruh pipeline (± 30–45 menit).
   - `MODE <- "nb"` → hanya evaluasi binomial negatif (± 70 detik).
3. Klik tombol **Source** (atau `Source("R/analisis_kategorik.R")` di console).

Yang terjadi setelahnya:

| Yang muncul di console | Artinya |
|---|---|
| `Folder project : ...` | folder project terdeteksi otomatis, aman walau RStudio dibuka dari folder lain |
| `Memasang paket: ...` | paket R belum ada, R mengunduhnya sendiri (hanya sekali pertama) |
| `== 1. DATA MASUK ==` | XPT 1,2 GB sedang dibaca — ini yang paling lama di tahap awal |
| `== 7. BERKAS KELUARAN ==` | selesai; semua tabel CSV dan 3 grafik PNG sudah ditulis |

Hasilnya **tidak** muncul sebagai variabel di panel Environment (Environment
menampilkan skrip yang di-source, bukan tabel yang ditulis ke file). Semua
keluaran ditulis ke `output/tables/*.csv` dan `output/figures/*.png` — buka
berkas itu langsung dari RStudio lewat `file.edit()` atau tab Files.

> Sesi RStudio **tidak** ikut tertutup setelah mode `"nb"` selesai. Skrip
> memanggil `quit()` hanya kalau dijalankan non-interaktif (`Rscript`), jadi
> di RStudio skrip berhenti dan hasilkannya bisa langsung dibaca di console.

**Di VSCode** (ekstensi R / REditorSupport): buka folder `ADKproj`, tekan
`Ctrl+Shift+S` (Source) atau klik "Run Source".

**Bertahap:** letakkan kursor di dalam satu bagian (mis. bagian 5), lalu
`Ctrl+Enter` untuk menjalankan bagian itu saja.

> Skrip mencari folder project secara otomatis (mencari `sprint.md`), jadi tetap
> jalan walau working directory berbeda antara RStudio dan VSCode.

> **Kalau RStudio "hang" di tahap awal:** itu `read_xpt` membaca XPT 1,2 GB.
> Jangan klik Stop — tunggu. RAM 8 GB cukup, tapi butuh waktu.

### Prasyarat

1. R terpasang (teruji pada R 4.5.1 di Windows) — https://cran.r-project.org
2. Ekstensi **R** di VSCode + `install.packages("languageserver")` di R console
3. `LLCP2023.XPT` ada di `data/raw/` (unduh dari CDC, ekstrak dari zip)

> **Waktu jalan:** di laptop dengan RAM 8 GB, skrip penuh butuh **± 30–45 menit**
> di `LLCP2023.XPT` asli. Bagian yang paling lama adalah bagian 6 (analisis
> bobot survei): `svyciprop` dengan 2.146 stratum butuh beberapa menit per
> kategori. Ini normal, bukan macet — biarkan jalan.
>
> Kalau RAM terbatas, jalankan per bagian (`Ctrl+Enter`) dari skrip yang sudah
> memuat `dat_clean.rds`, atau turunkan `MAX_ROWS_MODEL`.

### Kustomisasi cepat

Ubah bagian atas skrip:

```r
RESP_MN  <- "GENHLTH"    # respons multinomial
RESP_CNT <- "MENTHLTH"   # respons cacahan
REF_LEVEL <- "Baik"      # kategori acuan
PREDICTOR <- c("SEXVAR", "EDUCA", "AGEG5YR")
MAX_ROWS_MODEL <- 50000  # batas baris untuk glm.nb / zeroinfl
MODE <- "full"           # "full" = semua pipeline; "nb" = hanya binomial negatif (~70 detik)
```

---

## 5. Alur Kerja (ringkas dari `tutorial.md`)

```
Unduh LLCP2023.XPT  ->  data/raw/
        ↓
baca + bersihkan   ->  data/clean/dat_clean.rds
        ↓
EDA                ->  output/tables/, output/figures/
        ↓
model + diagnostik ->  tabel RRR/IRR + CI 95%
        ↓
tulis laporan (Bahasa sendiri, angka dari output R)
```

---

## 6. Aturan yang Tidak Boleh Dilanggar (dari `sprint.md`)

1. Data asli, bersumber jelas — **bukan** salinan Kaggle.
2. Syntax wajib disertakan sebagai berkas `.R` terpisah agar bisa direproduksi.
3. **Dilarang copy-paste hasil AI ke laporan.** AI hanya membantu memahami
   materi atau memperbaiki tulisan. Setiap bagian harus dipahami, diverifikasi,
   dan ditulis dengan bahasa sendiri. Anggota bisa diminta menjelaskan isi
   laporan.
4. Seluruh anggota wajib berkontribusi; pembagian tugas dicantumkan di laporan.
5. Jangan mengarang angka, referensi, atau DOI — semua angka berasal dari
   output R yang benar-benar dijalankan.

Aturan tambahan untuk penggunaan Claude CLI di proyek ini: boleh menulis dan
menjelaskan kode R, memeriksa asumsi, menjelaskan arti output, mengusulkan
model; **tidak** menulis paragraf laporan. Setiap keputusan (variabel,
penggabungan kategori, model) harus disertai alasan statistik yang bisa
dijelaskan kelompok.

---

## 7. Jadwal (dari `sprint.md`)

| Tanggal | Target | Keluaran |
|---|---|---|
| Sen 30 Nov | Konfirmasi tema, unduh data, setup R + VSCode, pilih variabel | `data/raw/LLCP2023.XPT`, dataset.md §6 terisi |
| Sel 1 Des | Pembersihan data + eksplorasi | tabel/gambar awal |
| Rab 2 Des | Model utama + uji asumsi | output RRR/IRR + CI |
| Kam 3 Des | Diagnostik, perbandingan model, sensitivitas bobot | tabel perbandingan |
| Jum 4 Des | Tulis Bab I–III (+ cari 5 jurnal), mulai Bab IV | draf Bab I–III |
| Sab 5 Des | Selesaikan Bab IV–V, abstrak, lampiran, format | draf lengkap PDF |
| Min 6 Des | Cek akhir, penamaan berkas, unggah sebelum sore | `Kelas_NamaKelompok_Laporan.pdf` |

Pembagian tugas dan keputusan model: isi di bagian bawah `sprint.md`.

---

## 8. Checklist Analisis (dari `sprint.md`)

- [ ] Jenis variabel jelas dan alasan metode dipilih dibanding alternatif
- [ ] Tabel frekuensi, proporsi, kontingensi, dan visualisasi yang informatif
- [ ] Data hilang dan kategori jarang ditangani dan dijelaskan
- [ ] Hipotesis, statistik uji, taraf signifikansi, dan keputusan ditulis eksplisit
- [ ] Asumsi diperiksa: independensi, multikolinearitas, kecukupan data per kategori, overdispersi
- [ ] Ukuran efek (RRR / OR / IRR) beserta selang kepercayaan, bukan hanya p-value
- [ ] Evaluasi kecocokan model (LRT, AIC/BIC, pseudo R², akurasi klasifikasi)
- [ ] Interpretasi dalam konteks tema; bedakan asosiasi dari sebab-akibat
- [ ] Keterbatasan: survei telepon, self-report, bobot survei, batas 30 hari

## 9. Format Laporan

- Halaman judul; abstrak ≤ 200 kata; Bab I–V; daftar pustaka ≥ 5 artikel jurnal
  (satu gaya sitasi konsisten, mis. APA); lampiran (cuplikan data, kode, output)
- A4; margin kiri 3 cm, atas/kanan/bawah 2,5 cm
- Times New Roman atau Arial 12 pt, spasi 1,5, rata kiri-kanan; minimal 20 halaman
- Tabel: nomor dan judul **di atas**. Gambar: nomor dan judul **di bawah**
- Persamaan memakai equation editor dan bernomor
- Nama berkas akhir: `Kelas_NamaKelompok_Laporan.pdf`

---

## 10. Catatan Penting untuk Analisis

- **Nama variabel BRFSS berbeda antar tahun** dan berkasnya bisa menulis `_NAMA`
  atau `X_NAMA`. Selalu cek `codebook23_llcp-v2-508` sebelum memakai kode.
- **Kategori sangat jarang** perlu digabung, dengan alasan yang ditulis di laporan.
- **Model ordinal (`polr`)** mengasumsikan odds proporsional. Bandingkan dengan
  multinomial, lalu jelaskan alasan memilih salah satunya.
- **Independensi** asumsi bisa dilanggar desain survei; bagian bobot survei
  (bagian 6 skrip) adalah analisis sensitivitas untuk hal itu.
- **Dengan >400.000 baris**, hampir semua p-value signifikan. Fokus pada ukuran
  efek (RRR/IRR + CI 95%) dan makna praktisnya, bukan pada p-value.
- `glm.nb` dan `zeroinfl` bisa lambat pada data penuh — skrip membatasi baris
  lewat `MAX_ROWS_MODEL` dan mencatatnya di keluaran (wajib ditulis di
  metodologi bila dipakai).
- Overdispersi `MENTHLTH` **sudah diuji empiris** di data asli — angka,
  perbandingan model, dan batasannya di bagian 11.
- **Struktur desain survei BRFSS 2023 sudah diverifikasi ke codebook** —
  termasuk fakta bahwa `_PSU` = Annual Sequence Number (unik per state), bahwa
  101 stratum hanya punya 1 PSU, dan bahwa **tidak ada replicate weight** di
  berkas publik 2023. Lihat bagian 11.6. Jangan menulis di laporan bahwa
  ada BRR/JK atau bahwa PSU adalah cluster rumah tangga.

---

## 11. Overdispersi pada Respons Cacahan `MENTHLTH` (hasil run nyata)

Bagian ini mendokumentasikan angka yang **benar-benar keluar dari R** di data
asli `LLCP2023.XPT` (n = 433.323 baris; 371.923 baris lengkap-case setelah
pembersihan dan filter `complete.cases`). Gunanya sebagai bahan Bahasan
Bab IV — **tulis sendiri dengan bahasa kelompok**, jangan disalin apa adanya.

### 11.1 Bentuk distribusi (`data/clean/dat_clean.rds`, n = 371.923)

| Besaran | Nilai |
|---|---|
| Mean | 4,407 |
| Variance | 69,409 |
| Rasio var/mean | **15,7495** |
| Proporsi nol | **59,80%** |
| Proporsi ≥ 20 hari | 9,54% |
| Proporsi ≥ 25 hari | 7,14% |
| Proporsi = 30 hari (plafon) | 6,01% |
| Median | 0 |
| Min / Maks | 0 / 30 |

Rasio var/mean = 15,75 (jauh di atas 1) → **overdispersi terkonfirmasi**, bukan
sekedar dugaan. Penyebabnya struktural, bukan salah model:

1. **Massa nol sangat besar** (59,80%). Pada kodebook, `88 = None` berarti
   "tidak ada hari", yaitu 0 hari — ini nilai yang sah, bukan kode hilang.
2. **Distribusi miring ke kanan**: median 0, mean 4,41.
3. **Batas atas 30 hari** (6,01% tepat di 30). Observasi yang menumpuk di
   plafon membuat varian di ujung atas membesar.
4. **Heaping di kelipatan 5** — lihat 11.1c. Ini penyumbang utama yang
   sering terlewat.

Validasi kode `MENTHLTH` setelah pembersihan: **31 nilai unik (0 sampai 30,
lengkap tanpa celah), tanpa NA, tanpa nilai > 30 atau < 0**. Sumber: tabel
`output/tables/tab01b_distribusi_cacahan.csv`.

### 11.1c Pola "Heaping" pada `MENTHLTH` (hasil run nyata, sudah diverifikasi)

Histogram `MENTHLTH` terlihat **bergigi-gigi**: ada puncak tinggi di 0, 5, 10,
15, 20, 25, 30, dan celah di antara nilai-nilai itu. Ini **bukan** grafik yang
rusak dan **bukan** data hilang — ini pola pembulatan jawaban (heaping).

Bukti kuantitatif (dari `output/tables/tab01b_distribusi_cacahan.csv`):

| Kelompok | n | Proporsi |
|---|---|---|
| Kelipatan 5 (0, 5, 10, 15, 20, 25, 30) | 299.753 | **80,60%** |
| Bukan kelipatan 5 | 72.170 | 19,40% |

Rincian proporsi di dalam kelompok kelipatan 5:

| Nilai | 0 | 5 | 10 | 15 | 20 | 25 | 30 |
|---|---|---|---|---|---|---|---|
| % dari kelompok kelipatan 5 | 74,20% | 5,95% | 4,57% | 4,22% | 2,69% | 0,92% | 7,45% |

**Kenapa terjadi ini?** Menurut codebook CDC
(`USCODE23_LLCP_021924.HTML`, Section 02.02), `MENTHLTH` adalah hasil
pertanyaan langsung: *"Now thinking about your mental health, which includes
stress, depression, and problems with emotions, for how many days during the
past 30 days was your mental health not good?"* Kode `88 = None` (257.026
responden di data penuh) berarti nol hari.

Karena pertanyaannya menuntut responden menghitung "berapa hari dalam 30 hari",
mereka cenderung menjawab dalam satuan minggu — 5, 10, 15, 20, 25, 30. Itulah
sumber heaping. Konsekuensinya untuk analisis:

- Distribusi **tidak** bisa diasumsikan "hampir normal" atau "hampir geometrik"
  hanya dari mean dan varians.
- Heaping ini adalah **salah satu penyebab overdispersi** yang terukur
  (rasio var/mean = 15,75), di luar massa nol dan plafon atas 30 hari.
- Klaster nilai yang sangat jarang (mis. 19 hari: n = 46; 24 hari: n = 103)
  berarti model harus tetap hati-hati, dan nilai-nilai itu sebaiknya tidak
  digabung ke kategori "lain" tanpa alasan statistik.

> Untuk Bab IV: kalau histogram dipakai, tulis eksplisit bahwa gigi-gigi di
> grafik adalah **pola pembulatan jawaban**, bukan kesalahan data. Analisis ini
> juga alasan kenapa overdispersi harus ditangani eksplisit (Poisson → Negatif
> Binomial), bukan diasumsikan hilang sendiri.

### 11.1b Multikolinearitas (hasil run nyata)

Pemeriksaan VIF (`car::vif`, bagian 4 skrip) pada model pembanding biner:

| Prediktor | GVIF | Df | GVIF^(1/(2·Df)) |
|---|---|---|---|
| `SEXVAR` | 1,0068 | 1 | 1,0034 |
| `EDUCA` | 1,0335 | 5 | 1,0033 |
| `AGEG5YR` | 1,0367 | 12 | 1,0015 |

Semua nilai GVIF^(1/(2·Df)) **jauh di bawah 5** → tidak ada multikolinearitas
yang mengganggu. Landasan wajar: `SEXVAR` (jenis kelamin), `EDUCA` (pendidikan),
dan `AGEG5YR` (umur) mengukur hal yang berbeda dan tidak saling tumpang tindih.

Uji yang sama untuk model multinomial (tabel RRR) sudah tercermin di tabel
`tab05_rrr_multinomial.csv` — tidak ada koefisien dengan SE yang tidak wajar
besar.

### 11.2 Perbandingan model (n = 50.000, sampel acak sesuai `MAX_ROWS_MODEL`)

> Ringkasan. Versi lengkap dengan CI theta, data penuh, Vuong, GOF, dan
> struktur nol ada di **11.2b**.

| Model | Deviance/df | Pearson χ²/df | Theta | AIC |
|---|---|---|---|---|
| Poisson | 10,636 | **15,624** | — | 607.431,52 |
| Binomial Negatif (NB) | 0,789 | 0,760 | 0,1731 | 202.940,57 |
| Zero-Inflated NB (ZINB) | — (tidak terdefinisi) | 0,913 | 0,8096 | 200.005,41 |

> Dua kolom sengaja dipisah. **Deviance/df** dan **dispersi Pearson** adalah
> statistik berbeda; untuk NB nilainya tidak sama (0,789 vs 0,760).
>
> Dispersion Pearson **harus diminta eksplisit** lewat
> `residuals(model, type = "pearson")`. Dua jebakan:
> - `residuals(pois)` (default `glm`) mengembalikan residu **deviance**,
>   jadi angkanya sama dengan deviance/df (10,636), bukan Pearson.
> - `pois$residuals` menyimpan residu **pearson-mentah** (y − mu), sehingga
>   kalau residu ini langsung dikuadratkan dan dibagi df hasilnya **1,745** —
>   angka yang terlihat "overdispersi modest" padahal overdispersinya jauh
>   lebih besar. Dispersion yang benar: `sum((y - mu)^2 / mu) / df` = 15,624.

LRT Poisson vs NB: χ² = 404.492,944, df = 1, p < 2,2e-16 → NB **jauh** lebih
baik daripada Poisson. Deviance/df Poisson 10,636 (>1) dan Pearson 15,624 (>1)
keduanya memutuskan: asumsi variance = mean Poisson **tidak terpenuhi**.
Setelah NB, kedua ukuran turun ke bawah 1 (0,789 dan 0,760) → overdispersi
sudah tertangani.

Vuong NB vs ZINB: z = −27,62 (raw), p < 2,2e-16, H_A = model2 > model1 →
**ZINB lebih baik** dari NB, dan selisih AIC-nya (≈ 2.935) cukup besar untuk
dibandingkan secara meaningful — bukan selisih yang bisa diabaikan.

### 11.2b Evaluasi binomial negatif lengkap (hasil run nyata, 72 detik)

Bagian ini dihasilkan oleh `MODE <- "nb"` (jalankan hanya bagian 4.2 dari
`data/clean/dat_clean.rds`, tanpa membaca XPT 1,2 GB). Semua angka di bawah
berasal dari run nyata.

**Overdispersi (n = 50.000, `MAX_ROWS_MODEL`)**

| Model | Pearson χ²/df | Deviance/df | Theta | AIC |
|---|---|---|---|---|
| Poisson | 15,624 | 10,636 | — | 607.431,52 |
| Binomial Negatif | 0,760 | 0,789 | 0,1731 | 202.940,57 |
| Zero-Inflated NB | 0,913 | — | 0,8096 | 200.005,41 |

LRT Poisson vs NB: χ² = 404.492,944, df = 1, p < 2,2e-16.
AIC Poisson → NB turun **404.491** poin — jauh melampaui aturan praktis ΔAIC > 10.

**CI theta (profile likelihood, theta benar-benar dikunci)**

θ = 0,1731 dengan 95% CI **0,1700 – 0,1761**. Cara hiturnya: `theta` **dikunci**
pada nilai kandidat lewat `MASS::negative.binomial(theta = theta)` lalu
log-likelihood dihitung **pada data yang sama dengan model** (50.000 baris),
dan batas CI dicari sebagai **akar** `ll(θ) − cut = 0` di kedua sisi estimasi
(`uniroot`), dengan `cut = ll_max − ½·χ²(0,95; 1 df)`. Kenapa dikunci:
`MASS::glm.nb(init.theta = theta)` tetap mengestimasi ulang theta sehingga
log-likelihood tidak pernah berubah dan CI menjadi datar (NA). Arti praktis:
CI-nya sempit dan seluruhnya **di bawah 1**, jadi dispersi memang masih
tersisa — tidak boleh diklaim bahwa overdispersi "hampir hilang".

> Kenapa CI-nya sempit? Karena n = 50.000. Profil likelihood-nya benar-benar
> tajam: pada θ = 0,170 nilai 2·(ll_max − ll) = 3,93, hampir menyentuh
> ambang χ²(0,95; 1 df) = 3,84; pada θ = 0,15 sudah 248, dan pada θ = 0,20
> sudah 266. Jadi CI sempit di sini **tidak** berarti theta dikunci, melainkan
> karena informasinya banyak. Kalau nanti dievaluasi pada sampel lebih kecil,
> CI-nya akan jauh lebih lebar.

> **Jebakan ekstraksi batas (sudah diperbaiki).** Versi lama memakai grid
> kandidat dan mengambil **titik ujung grid** (`below[1]` dan
> `rev(below)[1]`) — hasilnya bukan interval likelihood, melainkan sekadar
> rentang grid, dan kebetulan persis 0,3·θ̂ sampai 3,0·θ̂ (0,0519–0,5192).
> Angka itu **tidak boleh dipakai**. Perbaikan: akar likelihood sejati di
> kedua sisi, dihitung pada data yang sama dengan model.

**Data penuh (n = 371.923)**

| Quantity | Nilai |
|---|---|
| Theta | 0,1736 |
| AIC | 1.510.604 |
| Pearson χ²/df | 0,761 |
| IRR + CI | `tab04b_irr_nb_data_penuh.csv` |

Baris "data penuh" ini juga tersimpan di `tab04c_uji_overdispersi_nb.csv`
(baris `Theta NB (data penuh)`, `Pearson dispersi NB (data penuh)`,
`AIC NB (data penuh)`, `logLik NB (data penuh)`), jadi angkanya bisa dicek
langsung dari CSV — bukan hanya dari log konsol.

**Perbandingan model count (tab04d)** — NB vs ZINB

| Metode Vuong | Z | p | Kesimpulan |
|---|---|---|---|
| Raw | −27,62018 | < 2,2e-16 | ZINB lebih baik |
| AIC-corrected | −27,58259 | < 2,2e-16 | ZINB lebih baik |
| BIC-corrected | −27,41683 | < 2,2e-16 | ZINB lebih baik |

> Perbaikan penting: NB dan ZINB **harus difit pada data yang sama** supaya
> uji Vuong sah. Versi sebelumnya membandingkan model yang dilatih pada
> potongan data berbeda — hasil itu tidak valid dan tidak boleh dipakai.

**Kecocokan model (GOF by fitted-mean decile, tab09)**
Rasio observed/expected per desil = **0,9602 – 1,0500**. Semua desil dalam
rentang ±5% → tidak ada desil yang menyimpang, model NB adequate secara
praktis.

**Struktur nol (tab10)**
Proporsi nol teramati **59,80%** vs implikasi model NB **57,82%** (selisih
−1,98 poin persen). Jadi NB sudah menangkap sebagian besar pola nol; selisih
kecil ini ikut menjelaskan kenapa ZINB menang telak di AIC (ZINB menambahkan
komponen nol eksplisit yang NB tidak punya).

Proporsi nol menurut kategori:

| EDUCA | n | % nol | Rata-rata |
|---|---|---|---|
| Tidak sekolah | 381 | 69,82 | 4,33 |
| SD ke bawah | 5.961 | 67,15 | 4,85 |
| SMP | 13.196 | 57,18 | 6,47 |
| SMA | 90.787 | 60,60 | 5,02 |
| Diploma/SMK | 99.232 | 57,93 | 4,98 |
| Perguruan tinggi | 162.366 | 60,42 | 3,53 |

| SEXVAR | n | % nol | Rata-rata |
|---|---|---|---|
| Laki-laki | 180.860 | 65,66 | 3,69 |
| Perempuan | 191.063 | 54,26 | 5,08 |

**Cara menghitung CI (penting untuk ditanyakan dosen)**
Selang confidence koefisien pada `tab04_irr_binomial_negatif.csv` dan
`tab04b_irr_nb_data_penuh.csv` dihitung **manual dari `vcov()` (Wald)**,
bukan lewat `confint()`. Alasan: `MASS::confint.glm` memakai **profile
likelihood** — tiap koefisien harus difit ulang berkali-kali. Pada 371.923
baris dengan 20 parameter proses itu berjalan lebih dari 2 menit **per model**
dan tidak selesai. Wald memakai matriks covariance yang sama dengan yang
dipakai `summary()`, jadi angkanya konsisten dengan tabel model — dan CI
tersebut sudah dijaga membungkus estimat (skrip `stop()` kalau tidak).

> Catatan kolom: di kedua tabel IRR itu, kolom `estimate`, `conf.low`, dan
> `conf.high` berada pada **skala IRR** (sudah di-exponent), sedangkan kolom
> `std.error_log` berada pada **skala log**. Karena itu `std.error_log`
> sengaja diberi nama tersebut — kalau dinamai `std.error` saja, pembaca
> bisa salah mengira itu SE dari IRR. Kolom `statistic` = z dan `p.value`
> sudah konsisten dengan skala log.

### 11.3 Catatan penting sebelum memilih model

- **AIC count-model tidak bisa dibandingkan dengan AIC `polr`.** Model
  ordinal (`polr`) memakai skala likelihood yang berbeda dari model cacahan,
  jadi angka-angka AIC-nya **tidak boleh disandingkan** dengan tabel di atas.
  Perbandingan yang sah hanya di dalam satu keluarga model (Poisson/NB/ZINB).
- **Pola nol sangat bergantung pada prediktor.** Pemeriksaan deskriptif pada
  data lengkap menunjukkan proporsi nol naik monotonis dari 34,80%
  (18–24 tahun) → 79,42% (80+), dan berbeda antara pria (65,66%) dan
  perempuan (54,26%). Justru kondisi "komponen nol independen dari prediktor"
  yang menjadi asumsi ZINB **tidak terpenuhi** di sini. Ini wajib jadi catatan
  keterbatasan kalau ZINB dipakai: AIC dan Vuong memang mendukung ZINB,
  tetapi asumsi strukturnya tidak terpenuhi bersih.
- **Batas atas 30 hari tidak dimodelkan** oleh Poisson/NB/ZINB mana pun.
  Semua model cacahan di sini adalah **pendekatan**; hal ini wajib dinyatakan
  di bagian keterbatasan.

### 11.4 Yang belum boleh disimpulkan sendiri

Angka di atas bersifat deskriptif dan diagnostik. **Kesimpulan** (model mana
yang dipakai, apakah `MENTHLTH` diperlakukan sebagai ordinal, bagaimana membaca
IRR) adalah keputusan kelompok dan harus disertai alasan statistik yang bisa
dijelaskan. Hal-hal yang masih harus dijawab kelompok:

- [ ] Apakah `MENTHLTH` dipakai sebagai respons utama, atau cukup pelengkap
      tema? (memengaruhi kelengkapan model yang fitting-nya berat)
- [ ] Kalau dipakai sebagai respons cacahan, apakah NB sudah dianggap memadai
      (berdasar LRT + AIC + dispersi Pearson), atau ZINB dipakai dengan catatan
      keterbatasan asumsi?
- [x] Uji asumsi proportional odds untuk model ordinal `polr` sudah dijalankan
      (LRT `polr` vs `multinom`) — hasilnya di bagian 11.9.
- [ ] Bagaimana `MENTHLTH` diperlakukan di bagian sensitivitas bobot survei
      (bagian 6 skrip)?

### 11.5 Catatan tentang model multinomial (sudah diverifikasi)

Model multinomial di bagian 5 **sudah diuji** dengan tiga pembanding
independen, dan hasilnya konsisten:

1. Probabilitas yang dihitung manual dari `coef()` + `model.matrix()` cocok
   **persis** (selisih maksimum 0) dengan `predict(type = "probs")`.
2. Model yang difit ulang dengan **kategori acuan berbeda** ("Sangat buruk")
   menghasilkan probabilitas yang sama (selisih maksimum 0,0004) — artinya
   hasil tidak bergantung pada pilihan acuan.
3. Pada **sampel seimbang** (3.000 kasus per kategori), kelima kategori
   muncul sebagai prediksi — jadi model memang bisa memprediksi semuanya.

**Tapi ada dua hal yang harus jujur ditulis di Bab IV:**

- **Model praktis tidak pernah memprediksi "Sangat baik" maupun "Sangat
  buruk"** pada data asli (0 dari 371.923 kasus). Ini bukan bug, tapi
  konsekuensi model: karena pendidikan dan usia sangat menurunkan peluang
  "Sangat baik" relatif terhadap "Baik", kategori itu hampir selalu tenggelam
  di balik "Baik"/"Cukup" saat diambil probabilitas terbesar. Konsekuensinya,
  **akurasi klasifikasi 0,3786 hampir sama dengan baseline** selalu menebak
  kategori modus. Baseline-nya: proporsi "Baik" = 33,53% (dari
  `tab01_frekuensi_respons.csv`), jadi model hanya menang **+4,3 poin
  persen** dari tebakan bodoh. Akurasi **tidak boleh** dipakai sebagai
  argumen bahwa model "bagus".
- **Pseudo-R² McFadden hanya 0,0303** — kecil, artinya explainance model
  terbatas. Yang bermakna di laporan ini adalah **ukuran efek (RRR + CI 95%)**,
  bukan akurasi prediksi.

> Tabel `output/tables/tab06_klasifikasi.csv` akan terlihat "aneh" karena dua
> kategori selalu nol. Jelaskan hal ini di laporan, jangan sajikan tabel itu
> apa adanya tanpa penjelasan.

### 11.6 Struktur desain survei BRFSS 2023 (sudah diverifikasi dari codebook)

Bagian 6 skrip (analisis sensitivitas bobot survei) memakai `survey::svydesign`.
Struktur variabel desainnya **bukan** yang diasumsikan awal, jadi sudah dicek
langsung ke codebook CDC `USCODE23_LLCP_021924.HTML` dan ke data asli:

| Variabel | Arti menurut codebook | Bukti di data |
|---|---|---|
| `_PSU` | "Primary Sampling Unit (Equal to Annual Sequence Number)" — nilainya **unik untuk sebuah state dalam setahun** | 26.444 nilai unik; tiap pasangan (state, PSU) unik (433.323 = nrow) |
| `_STSTR` | "Sample Design Stratification Variable" (sebelum 2011: gabungan `_STATE` + `_GEOSTR` + `_DENSTR2`) | 2.146 stratum; **setiap stratum hanya berisi satu state** (STATE per STSTR maksimum = 1) |
| `_LLCPWT` | "Final weight: Land-line and cell-phone data" | 241.959 nilai unik, rentang 0,16–69.785,82 |

Konsekuensi praktis yang harus diketahui kelompok:

1. **PSU di dalam satu stratum hanya berisi SATU responden.** Karena itu 101 dari
   2.146 stratum hanya punya 1 PSU. Tanpa penanganan khusus, `survey` berhenti
   dengan pesan `Stratum (xxxx) has only one PSU at stage 1`. Skrip memakai
   `options(survey.lonely.psu = "certainty")` — PSU tunggal dianggap pasti
   (tidak menambah variance). Ini yang **sudah diuji jalan sampai selesai**
   pada `LLCP2023.XPT` asli.
2. **Tidak ada replicate weight (BRR/JK) di berkas publik 2023.** Sudah dicek
   seluruh 350 kolom: tidak ada `_REPW*`, `_REPM`, atau variabel bootstrap.
   Jadi estimasi varian hanya bisa lewat `strata` + `ids` + `weights`.
3. `_PSU` **tidak boleh** diperlakukan sebagai cluster lintas state, sebab
   nilainya berulang di banyak state sekaligus (17.349 dari 26.444 PSU muncul
   di lebih dari satu stratum). Kombinasi yang dipakai skrip adalah
   `ids = ~PSU, strata = ~STSTR, nest = TRUE`, sesuai dokumentasi paket
   `survey`.

> Untuk laporan: tulis bahwa selang confidence pada tabel berbobot berasal dari
> estimasi varian berbasis desain (`strata`/`ids`/`weights`) dengan
> penanganan PSU tunggal. Jangan menulis bahwa ada replicate weight.

### 11.7 Uji asumsi proportional odds — model ordinal vs multinomial (hasil run nyata)

`GENHLTH` (`GENHLTH` menurut codebook: "General Health", 5 kategori berurutan
dari "Excellent" sampai "Poor") **secara substantif bersifat ordinal**. Karena
itu model ordinal (`MASS::polr`) adalah kandidat yang wajar — dan hanya boleh
dipakai kalau asumsi **proportional odds** terbukti benar.

**Kenapa pakai LRT dan bukan uji Brant?** Paket `brant` tidak bisa dipasang di
lingkungan ini, dan uji Brant versi umum pedindokan parameter bebas sehingga
nilai p-nya tidak bisa dipercaya. Digunakan **uji likelihood-ratio (LRT)
terhadap model yang dibatasi parameternya**, yaitu membandingkan `polr`
(ordinal, dibatasi) dengan `multinom` (penuh):

- Kalau asumsi proportional odds **benar**, model ordinal adalah model
  multinomial yang **dibatasi parameternya** → keduanya bisa dibandingkan
  dengan LRT.
- Kedua model memakai **skala likelihood yang sama** (multinomial atas
  respons yang sama), jadi selisih log-likelihood bisa langsung diuji.
- Derajat bebas = selisih jumlah parameter bebas: 76 − 22 = 54.

Hasil di data penuh (n = 371.923):

| Besaran | Nilai |
|---|---|
| logLik `polr` (df = 22) | −518.547,9 |
| logLik `multinom` (df = 76) | −516.795,749 |
| Statistik LRT (χ²) | **3.504,207** |
| df | **54** |
| p-value | **< 1 × 10⁻³⁰⁰** (praktisnya 0) |
| AIC `polr` | 1.037.140 |
| AIC `multinom` | **1.033.743,50** |

Sumber: `output/tables/tab05b_uji_proportional_odds.csv`.

**Kesimpulan (terbukti dari data, bukan asumsi):** asumsi proportional odds
**DILANGGAR**. Model ordinal `polr` **tidak boleh dipakai** untuk data ini,
dan AIC `multinom` juga lebih kecil (1.033.743,50 < 1.037.140) sehingga
multinomial menang pada dua kriteria sekaligus.
> Untuk Bab IV: tulis alasannya secara berurutan — (1) `GENHLTH` memang
> ordinal sehingga `polr` **kandidat yang wajar**, tetapi (2) uji proportional
> odds menolaknya (LRT p < 0,001), sehingga (3) multinomial lebih tepat
> untuk data ini.

> **Jebakan urutan level (sudah diperbaiki).** `MASS::polr` membaca
> `levels(y)` sebagai **skala ordinal kumulatif**: level pertama dianggap
> paling rendah. Model multinomial di sini memakai `relevel()` supaya
> "Baik" menjadi kategori acuan — kalau respons yang *sama* dipakai untuk
> `polr`, urutannya terbalik ("Baik" dianggap lebih rendah dari
> "Sangat baik") dan koefisiennya tidak bermakna. Karena itu skrip memberi
> `polr` salinan respons dengan **urutan asli**
> (Sangat baik → Baik → Cukup → Buruk → Sangat buruk) sebagai faktor
> `ordered`, sedangkan multinomial tetap memakai "Baik" sebagai acuan.
>
> Angka yang lama (logLik −520.616,547; LRT 7.641,596; AIC 1.041.277,09)
> berasal dari `polr` yang difit pada skala terbalik itu, sehingga **tidak
> boleh dipakai**. Kesimpulannya sendiri tidak berubah: asumsi proportional
> odds tetap DILANGGAR dan multinomial tetap dipilih, hanya nilai
> statistiknya yang sekarang benar.

> Catatan pembulatan: nilai AIC yang dulu tertulis "1.033.744" berasal dari
> `cat()` yang memotong ke 7 digit signifikan. Angka yang benar (sudah
> dibulatkan 2 desimal) adalah **1.033.743,50**. Skrip sekarang memakai
> `format()` supaya angkanya tidak terpotong, dan `tab05b` menyimpan nilai
> AIC serta logLik secara eksplisit supaya bisa diverifikasi.
### 11.8 Analisis sensitivitas bobot survei (hasil run nyata)

Bagian 6 skrip membandingkan proporsi respons **tanpa bobot** dengan **dengan
bobot survei** (`survey::svydesign`, `ids = ~PSU`, `strata = ~STSTR`,
`weights = ~LLCPWT`). Angka di bawah keluar dari `LLCP2023.XPT` asli.

Proporsi respons `GENHLTH` (n = 371.923):

| Kategori | Tanpa bobot (%) | Dengan bobot (%) | Selisih (pp) |
|---|---|---|---|
| Sangat baik | 14,75 | 15,87 | **+1,12** |
| Baik | 33,53 | 31,93 | **−1,60** |
| Cukup | 32,99 | 33,22 | +0,23 |
| Buruk | 14,10 | 14,65 | +0,55 |
| Sangat buruk | 4,62 | 4,32 | −0,30 |

Sumber: kolom `persen` di `output/tables/tab01_frekuensi_respons.csv` (tanpa
bobot) dan `output/tables/tab07_proporsi_berbobot.csv` (dengan bobot).

CI 95% berbasis desain (dari `svyciprop`):

| Kategori | Proporsi (%) | 95% CI (%) |
|---|---|---|
| Sangat baik | 15,87 | 15,60 – 16,15 |
| Baik | 31,93 | 31,60 – 32,27 |
| Cukup | 33,22 | 32,88 – 33,56 |
| Buruk | 14,65 | 14,39 – 14,92 |
| Sangat buruk | 4,32 | 4,19 – 4,47 |

Seluruh angka di tabel ini berasal dari run nyata di `LLCP2023.XPT` dan
tersimpan di `output/tables/tab07_proporsi_berbobot.csv`.

Perbandingan RRR model multinomial tanpa bobot vs dengan bobot (tabel
`output/tables/tab08_perbandingan_bobot.csv`) menunjukkan arah efek yang
**konsisten** — bobot mengubah besaran efek, bukan arahnya. Contoh baris:

| Respons | Kategori | RRR tanpa bobot | RRR dengan bobot | 95% CI (dengan bobot) |
|---|---|---|---|---|
| Sangat buruk | (Intercept) | 0,288 | 0,473 | 0,341 – 0,657 |
| Sangat buruk | `SEXVARPerempuan` | 1,014 | 1,097 | 1,060 – 1,134 |
| Sangat buruk | `EDUCAPerguruan tinggi` | 0,041 | 0,026 | 0,019 – 0,036 |
| Sangat baik | `EDUCAPerguruan tinggi` | 0,437 | 0,495 | 0,346 – 0,706 |
| Buruk | `AGEG5YR50-54` | 2,075 | 1,998 | 1,902 – 2,099 |

> Poin untuk Bab IV: penggunaan bobot survei mengubah proporsi "Baik" sekitar
> 1,6 poin persen dan menaikkan "Sangat baik" sekitar 1,1 poin persen. Jadi
> analisis tanpa bobot bukan sekadar "penyederhanaan" — hasilnya berbeda
> secara nyata, dan angka yang dipakai di laporan sebaiknya berasal dari
> analisis berbobot. Namun selang confidence di tabel berbobot **sempit**
> (sekitar ±0,34 pp) karena varians dihitung dengan desain berlapis, bukan
> sebagai sampel acak sederhana; ini efek dari `svyciprop` dengan `strata`/
> `ids`/`weights`, dan harus dijelaskan di bagian metodologi.

### 11.9 Daftar berkas keluaran yang harus dicek setelah run

Setelah skrip selesai tanpa error, pastikan berkas berikut ada dan isinya
wajar. Kalau ada yang kosong atau angkanya aneh, jangan langsung dipakai di
laporan — periksa dulu.

| Berkas | Isi | Yang perlu dicek |
|---|---|---|
| `tab00_data_hilang.csv` | % data hilang per variabel | tidak ada variabel > 50% hilang tanpa catatan |
| `tab01_frekuensi_respons.csv` | frekuensi + % respons | total = 100% |
| `tab02_kontingensi_*.csv` | kontingensi proporsi baris | tiap baris jumlah ≈ 1 |
| `tab03_chi_square.csv` | chi-square + min frekuensi harapan | `min_expected` kecil → perlu catatan |
| `tab04_irr_binomial_negatif.csv` | IRR NB + CI (Wald, n = 50.000) | **CI harus membungkus IRR** (skrip sudah `stop()` kalau tidak) |
| `tab04b_irr_nb_data_penuh.csv` | IRR NB + CI (Wald, n = 371.923) | CI harus membungkus IRR |
| `tab04c_uji_overdispersi_nb.csv` | dispersi Pearson, LRT, theta + CI (sampel 50.000) **+ baris data penuh** | theta CI harus bukan NA; CI harus **sempit** (0,17–0,176), bukan lebar; baris data penuh harus ada |
| `tab04d_perbandingan_model_cacahan.csv` | Poisson/NB/ZINB + Vuong | NB & ZINB harus pada data yang sama |
| `tab05_rrr_multinomial.csv` | RRR + CI 95% | **CI harus membungkus RRR** (sudah dijaga `stop()`) |
| `tab05b_uji_proportional_odds.csv` | LRT `polr` vs `multinom` | p < 0,05 → ordinal tidak boleh dipakai |
| `tab06_klasifikasi.csv` | matriks konfusi | akan ada 2 kategori bernilai 0 (lihat 11.5) |
| `tab07_proporsi_berbobot.csv` | proporsi berbobot + CI | CI harus menyertakan titik estimat |
| `tab08_perbandingan_bobot.csv` | RRR tanpa vs dengan bobot | CI harus membungkus estimat |
| `tab09_gof_nb.csv` | observed vs expected per desil | rasio dalam ±5% |
| `tab10_struktur_nol_nb.csv` | % nol teramati vs implikasi model | selisih dalam ~2 pp |
| `gambar1_distribusi_respons.png` | `GENHLTH` menurut jenis kelamin | axis & legenda terbaca |
| `gambar2_histogram_cacahan.png` | histogram `MENTHLTH` | pola heaping kelipatan 5 terlihat |
| `gambar3_cacahan_by_sex.png` | `MENTHLTH` menurut jenis kelamin | axis & legenda terbaca |

---

## 12. Pustaka Acuan (cari & baca sendiri, jangan dikutip tanpa dibaca)

- Agresti, A. *Categorical Data Analysis* (regresi logistik multinomial, model cacahan)
- Hosmer, Lemeshow & Sturdivant, *Applied Logistic Regression*
- Hilbe, J. *Negative Binomial Regression*
- Minimal 5 artikel jurnal yang memakai BRFSS atau metode serupa — cari lewat
  Google Scholar dan baca sebelum disitasi.
