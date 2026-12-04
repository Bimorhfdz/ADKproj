# dataset.md — BRFSS 2023 (CDC)

## 1. Sumber data
- Nama: Behavioral Risk Factor Surveillance System (BRFSS) 2023
- Penyelenggara: CDC (Amerika Serikat), survei kesehatan telepon tahunan, data sekunder yang dapat ditelusuri
- Jumlah responden: sekitar 433 ribu baris
- Halaman resmi: https://www.cdc.gov/brfss/annual_data/annual_2023.html

## 2. File yang diunduh
| Keperluan | File | Link |
|---|---|---|
| Data utama (WAJIB) | LLCP2023XPT.zip -> LLCP2023.XPT | https://www.cdc.gov/brfss/annual_data/2023/files/LLCP2023XPT.zip |
| Codebook (WAJIB) | codebook23_llcp-v2-508.zip | https://www.cdc.gov/brfss/annual_data/2023/zip/codebook23_llcp-v2-508.zip |
| Definisi variabel hasil hitung | PDF calculated variables | https://www.cdc.gov/brfss/annual_data/2023/pdf/2023-calculated-variables-version4-508.pdf |
| Panduan bobot survei | PDF complex sampling weights | https://www.cdc.gov/brfss/annual_data/2023/pdf/Complex-Sampling-Weights-and-Preparing-Module-Data-for-Analysis-2023-508.pdf |

Catatan:
- Data utama hanya SATU file (LLCP2023.XPT). File lain adalah dokumentasi.
- Unduh dari CDC langsung, JANGAN dari salinan Kaggle (dosen tidak mengizinkan Kaggle).
- Simpan di folder `data/raw/`. Jangan diubah. Hasil olahan simpan di `data/clean/`.
- Jika link berubah, cari "BRFSS 2023 annual data" dari situs utama CDC.

## 3. Kandidat variabel
PENTING: nama dan kode di bawah ditulis dari ingatan umum, BELUM diverifikasi. Cek setiap variabel di codebook sebelum dipakai (kode kategori, kode hilang, pertanyaan survei).

### Respons multinomial (pilih satu)
- `GENHLTH`: status kesehatan umum (5 kategori, ordinal; kode 7 dan 9 = tidak tahu/menolak -> hilang)
- `_SMOKER3`: status merokok (4 kategori)
- `_BMI5CAT`: kategori BMI (4 kategori)

### Respons cacahan untuk binomial negatif (pilih satu)
- `MENTHLTH`: hari kesehatan mental buruk dalam 30 hari
- `PHYSHLTH`: hari kesehatan fisik buruk dalam 30 hari
- `POORHLTH`: hari aktivitas terganggu karena kesehatan
- Kode umum: 1–30 = jumlah hari; 88 = tidak ada (diubah menjadi 0); 77/99 = tidak tahu/menolak (hilang). Verifikasi di codebook.
- Peringatan: nilainya dibatasi maksimum 30 dan banyak nol, jadi bukan cacahan murni. Bahas di keterbatasan, dan bandingkan dengan Poisson, binomial negatif, dan zero-inflated/hurdle.

### Prediktor (kandidat)
- Umur (`_AGEG5YR`), jenis kelamin (`SEXVAR`), pendidikan (`EDUCA`), pendapatan (`_INCOMG1` atau sejenisnya), status kerja (`EMPLOY1`), aktivitas fisik, merokok, BMI.
- Gunakan prediktor yang tidak terlalu berkorelasi, dan cek multikolinearitas (VIF).

### Variabel desain survei (sudah diverifikasi ke codebook CDC 2023)
- `_LLCPWT` (bobot akhir), `_STSTR` (strata), `_PSU` (PSU)

Temuan dari codebook `USCODE23_LLCP_021924.HTML` (sudah dicek, bukan asumsi):
- `_PSU` = "Primary Sampling Unit (Equal to Annual Sequence Number)", nilainya
  unik untuk sebuah state dalam setahun.
- `_STSTR` = "Sample Design Stratification Variable"; tiap stratum hanya berisi
  satu state. Konsekuensinya: di dalam satu stratum, satu PSU hanya memuat SATU
  responden, dan 101 dari 2.146 stratum hanya punya 1 PSU (harus ditangani dengan
  `options(survey.lonely.psu = "certainty")`).
- Tidak ada replicate weight (BRR/JK) di berkas publik 2023 — sudah dicek
  seluruh 350 kolom. Estimasi varian hanya lewat `strata` + `ids` + `weights`.

## 4. Penanganan data hilang (aturan umum)
- Kode "tidak tahu", "menolak", dan blank diubah menjadi `NA`.
- Laporkan jumlah dan persentase hilang per variabel.
- Pilih complete-case untuk variabel terpilih, dan jelaskan jumlah baris sebelum dan sesudah.
- Kategori dengan frekuensi sangat kecil digabung, dan alasannya dijelaskan.

## 5. Sitasi data (isi lengkap tahunnya sesuai halaman CDC)
Centers for Disease Control and Prevention (2024). *Behavioral Risk Factor Surveillance System Survey Data, 2023*. U.S. Department of Health and Human Services. https://www.cdc.gov/brfss/annual_data/annual_2023.html

## 6. Hal yang masih harus diputuskan kelompok
- [ ] Tema kelompok (dari pembagian dosen): ______
- [x] Respons multinomial yang dipilih: `GENHLTH` (status kesehatan umum, 5 kategori ordinal; acuan model = "Baik")
- [x] Respons cacahan (jika tema memerlukan binomial negatif): `MENTHLTH` (hari kesehatan mental buruk, 0–30 hari)
- [x] Prediktor final: `SEXVAR` (jenis kelamin), `EDUCA` (pendidikan), `AGEG5YR` (kelompok umur 5 tahun)

Alasan singkat (bisa dipakai saat ditanya dosen):
- `GENHLTH` terisi untuk hampir semua responden, kategorinya jelas terurut, dan definisi
  di codebook CDC tidak ambigu.
- `MENTHLTH` dipakai sebagai model cacahan tersendiri (binominal negatif) untuk
  menunjukkan konteks "hari", bukan sekadar pelengkap.
- Ketiga prediktor tersedia lengkap, substantif jelas hubungannya dengan kesehatan,
  dan multikolinearitas sudah dicek dengan `car::vif`.
- Tidak ada kategori yang digabung: frekuensi tiap kategori sudah besar
  (lihat `output/tables/tab01_frekuensi_respons.csv`).
