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

Folder keluaran yang dibuat otomatis saat skrip dijalankan:

```
ADKproj/
├── data/
│   ├── raw/        # LLCP2023.XPT — unduh dari CDC, jangan diubah
│   └── clean/      # dat_clean.rds (hasil pembersihan)
├── R/
│   └── analisis_kategorik.R
└── output/
    ├── tables/     # tabel hasil (CSV), siap disisipkan ke laporan
    ├── figures/    # grafik (PNG 300 dpi)
    └── sessionInfo.txt
```

> **Kenapa `data/raw/` tidak ada di repository ini?**
> `LLCP2023.XPT` berukuran sekitar 100 MB, dan GitHub menolak berkas yang
> melebihi 100 MB. Karena itu berkas mentah **tidak** di-commit (lihat `.gitignore`).
> Unduh sendiri dari CDC, lalu ekstrak ke `data/raw/` sebelum menjalankan skrip:
> https://www.cdc.gov/brfss/annual_data/2023/files/LLCP2023XPT.zip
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

**Yang masih harus diputuskan kelompok** (`dataset.md` §6):
- [ ] Tema kelompok
- [ ] Respons multinomial terpilih
- [ ] Respons cacahan (bila tema perlu)
- [ ] Prediktor final

---

## 4. Skrip `R/analisis_kategorik.R`

Satu berkas yang menjalankan seluruh pipeline. Sudah diuji jalan sampai
selesai (exit code 0) memakai data simulasi — **belum** memakai LLCP2023.XPT asli.

### Isi skrip

| Bagian | Isi |
|---|---|
| 0. Konfigurasi | Respons, kategori acuan, prediktor, batas baris model, `set.seed` |
| 0.1. Deteksi project | otomatis menemukan folder project (aman di RStudio maupun VSCode) |
| 0.2. Paket | `install.packages` otomatis bila paket belum ada |
| 1. Baca data | `read_xpt` hanya kolom yang dipakai; pencocokan nama variabel (`_NAMA`, `X_NAMA`, `NAMA`) |
| 2. Pembersihan | kode 7/9/77/99 → NA, pelabelan faktor, laporan % data hilang, complete-case, simpan RDS |
| 3. EDA | frekuensi + proporsi, tabel kontingensi, chi-square + cek frekuensi harapan, deskripsi cacahan + cek overdispersi, 3 grafik PNG |
| 4. Asumsi | VIF (multikolinearitas), Poisson vs binomial negatif (LRT, AIC, theta), NB vs zero-inflated (Vuong) |
| 5. Model utama | regresi logistik multinomial: LRT, AIC, Anova II, **RRR + CI 95%**, pembanding ordinal `polr`, akurasi & pseudo-R² |
| 6. Sensitivitas bobot survei | `svydesign` → proporsi berbobot + CI, multinomial berbobot, `svyglm` |
| 7. Output | ringkasan angka untuk Bab IV + `sessionInfo()` |

### Cara menjalankan

**Di RStudio:** buka `R/analisis_kategorik.R`, `Source("R/analisis_kategorik.R")`.

**Di VSCode** (ekstensi R / REditorSupport): buka folder `ADKproj`, tekan
`Ctrl+Shift+S` (Source) atau klik "Run Source".

**Bertahap:** letakkan kursor di dalam satu bagian (mis. bagian 5), lalu
`Ctrl+Enter` untuk menjalankan bagian itu saja.

> Skrip mencari folder project secara otomatis (mencari `sprint.md`), jadi tetap
> jalan walau working directory berbeda antara RStudio dan VSCode.

### Prasyarat

1. R terpasang (teruji pada R 4.5.1 di Windows) — https://cran.r-project.org
2. Ekstensi **R** di VSCode + `install.packages("languageserver")` di R console
3. `LLCP2023.XPT` ada di `data/raw/` (unduh dari CDC, ekstrak dari zip)

### Kustomisasi cepat

Ubah bagian atas skrip:

```r
RESP_MN  <- "GENHLTH"    # respons multinomial
RESP_CNT <- "MENTHLTH"   # respons cacahan
REF_LEVEL <- "Baik"      # kategori acuan
PREDICTOR <- c("SEXVAR", "EDUCA", "AGEG5YR")
MAX_ROWS_MODEL <- 50000  # batas baris untuk glm.nb / zeroinfl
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

---

## 11. Pustaka Acuan (cari & baca sendiri, jangan dikutip tanpa dibaca)

- Agresti, A. *Categorical Data Analysis* (regresi logistik multinomial, model cacahan)
- Hosmer, Lemeshow & Sturdivant, *Applied Logistic Regression*
- Hilbe, J. *Negative Binomial Regression*
- Minimal 5 artikel jurnal yang memakai BRFSS atau metode serupa — cari lewat
  Google Scholar dan baca sebelum disitasi.
