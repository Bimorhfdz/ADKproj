# Kerangka Laporan (outline Bab I–V)

> **Ini kerangka dan titik-titik, bukan paragraf.** Setiap butir adalah hal
> yang harus dijawab kelompok dengan bahasa sendiri. Jangan menyalin butir ini
> mentah ke dalam laporan — yang boleh masuk laporan hanya hasil kerja
> kelompok sendiri, dan setiap anggota bisa ditanya dosen soal isinya.
>
> Angka yang disebut di bawah adalah **angka yang sudah terverifikasi** dari run R
> nyata (lihat `README.md` bagian 11 untuk sumbernya). Kalau angkanya berbeda
> di laporan kalian, salah satu dari dua: kalian jalankan ulang skripnya, atau
> ada yang keliru.

---

## Abstrak (maks. 200 kata)

Isi: (1) tujuan analisis — hubungan status kesehatan umum dengan faktor
demografi; (2) data: BRFSS 2023, n = 371.923; (3) metode: regresi logistik
multinomial + model cacahan binomial negatif, plus analisis sensitivitas bobot
survei; (4) temuan utama dalam 2–3 kalimat; (5) satu kalimat implikasi.

Jangan sertakan p-value bertumpuk di abstrak. Sebutkan ukuran efek.

---

## Bab I — Pendahuluan

**1.1 Latar belakang**
- BRFSS: survei kesehatan telepon tahunan CDC, cakupan seluruh 50 negara bagian + DC.
- Data 2023: 433.323 responden; data ini cocok untuk analisis data kategorik
  karena status kesehatan, pendidikan, dan umur semuanya berbentuk kategori.
- Fenomena yang membuat variabel ini penting: pola status kesehatan yang
  dilaporkan (self-reported) berbeda tegas menurut pendidikan dan umur — ini
  yang ingin diuji secara formal, bukan diasumsikan.
- Alasan memilih variabel ini (jawaban kelompok, bukan tempelan).

**1.2 Rumusan masalah** — bentuknya bisa: "Apakah terdapat hubungan antara
jenis kelamin, tingkat pendidikan, dan kelompok umur dengan status kesehatan
umum responden BRFSS 2023?" (tulis sendiri, sesuaikan tema kelompok).

**1.3 Tujuan** — 2–3 butir, selaras dengan rumusan masalah. Tidak lebih.

**1.4 Manfaat** — untuk pembacaan hasil dan positioning intervensi kesehatan
masyarakat.

**1.5 Batasan masalah** — POINT PENTING, dan nilainya sudah ada:
- Data 2023 saja (tanpa tren).
- Survei telepon → sampel non-telepon tidak terjangkau.
- Data self-report → recall bias dan bias sosial-budaya.
- Tidak ada replicate weight di berkas publik → CI berbasis desain saja.

**1.6 Sistematika penulisan** — 5 butir (bab I–V).

---

## Bab II — Landasan Teori

**2.1 Konsep data kategorik**
- Variabel kategorik: nominal, ordinal, biner; bedakan dengan data kontinu.
- Deskripsi umum: frekuensi, proporsi, tabel kontingensi.

**2.2 Analisis tabel kontingensi**
- Uji chi-square; asumsi: observasi independen, frekuensi harapan ≥ 5.
- Keterbatasan chi-square pada data besar: selalu signifikan → fokus ke ukuran efek.

**2.3 Regresi logistik multinomial**
- Asumsi respons > 2 kategori dan kategorinya **tak berurutan** (nominal).
- Relative Risk Ratio (RRR) — Jelaskan **beda RRR dengan OR**: pada multinomial
  RRR = odds relatif terhadap kategori acuan; bandingkan interpretasinya dengan
  odds ratio biner.
- Kategori acuan: "Baik". Rumuskan persamaan dan beri nomor.
- Asumsi: independensi, jumlah kategori cukup besar.

**2.4 Model cacahan (binomial negatif)**
- Poisson: asumsi var = mean.
- Overdispersi → NB dengan parameter θ.
- Zero-inflated: struktur dua bagian (kondisi "tidak mengalami" + jumlah hari).
- Kenapa `MENTHLTH` tidak bisa dianggap cacahan tak terbatas (batas 30 hari).

**2.5 Model ordinal (polr) dan asumsi proportional odds**
- Jelaskan asumsi yang dipakai dan bagaimana cara mengujinya.
- Alasan memilih multinomial (dan membandingkannya dengan polr).

**2.6 Analisis sensitivitas bobot survei**
- Mengapa data survei berbobot tidak bisa dianalisis seperti sampel acak sederhana.
- Strata, PSU, bobot akhir.
- Fungsi CI berbasis desain.

**2.7 Studi terdahulu** — min. 5 artikel jurnal, satu gaya sitasi (mis. APA).
> **Jangan sitasi yang belum dibaca.** Dosen bisa menanyakan isi tiap artikel.

---

## Bab III — Data dan Metodologi

**3.1 Sumber dan pengumpulan data**
- BRFSS 2023, CDC. Link resmi + sitasi lengkap (ada di `dataset.md` §5).
- Tipe: data sekunder, survei cross-sectional.
- Populasi sasaran vs sampel; justifikasi 433.323.

**3.2 Variabel yang digunakan** — tabel: variabel, tipe, definisi, kode.
| Variabel | Peran | Tipe | Definisi |
|---|---|---|---|
| `GENHLTH` | respons | ordinal 5 kategori | status kesehatan umum |
| `MENTHLTH` | respons (cacahan) | count 0–30 | hari kesehatan mental buruk |
| `SEXVAR` | prediktor | biner | jenis kelamin |
| `EDUCA` | prediktor | ordinal 6 tingkat | pendidikan |
| `AGEG5YR` | prediktor | ordinal 13 kelompok | kelompok umur 5 tahun |
| `_LLCPWT`, `_STSTR`, `_PSU` | desain | — | bobot, strata, PSU |

**3.3 Pengolahan data**
- Kode "tidak tahu"/"menolak" → NA (88 pada MENTHLTH → 0, bukan NA).
- Tabel data hilang: `tab00_data_hilang.csv` (BMI5CAT 9,35%; SMOKER3 5,32%;
  MENTHLTH 1,87%; AGEG5YR 1,80%; EDUCA 0,54%; GENHLTH 0,29%).
- Complete case: 433.323 → 371.923 baris (61.400 terbuang, 14,2%).
- **Tidak ada penggabungan kategori** — jelaskan alasannya (frekuensi tiap
  kategori sudah besar; `Sangat buruk` 4,62%).
- Reynolds & Levy → justifikasi batas minimum sel 5 sudah terpenuhi.

**3.4 Teknik analisis**
- Tuliskan alur: deskriptif → uji asumsi → model utama → sensitivitas.
- Pemeriksaan asumsi: VIF (multikolinearitas) — semua GVIF^(1/(2·Df)) ≈ 1,00–1,01
  (SEXVAR 1,0034 · EDUCA 1,0033 · AGEG5YR 1,0015) → tidak ada multikolinearitas;
  uji proportional odds; uji dispersi.
- Taraf signifikansi α = 0,05 (kalimat sendiri).
- Perangkat lunak: R 4.5.1 + paket haven, dplyr, nnet, MASS, pscl, car, survey.
- **Catatan metode**: model cacahan (Poisson/NB/ZINB) dijalankan pada sampel acak
  50.000 baris demi efisiensi (`MAX_ROWS_MODEL`) — ini WAJIB mentioned di
  metodologi. Model multinomial dan analisis berbobot tetap memakai seluruh
  371.923 baris.

**3.5 Prosedur analisis**
- Uji chi-square untuk asosiasi awal.
- Regresi multinomial (acuan "Baik"); interpretasi RRR + CI 95%.
- Perbandingan model (LRT, AIC, pseudo-R²).
- Model NB untuk MENTHLTH + perbandingan Poisson/NB/ZINB.
- Analisis sensitivitas berbobot.

---

## Bab IV — Hasil dan Pembahasan

**4.1 Deskripsi data** — pakai `tab01_frekuensi_respons.csv`,
`tab01b_distribusi_cacahan.csv`, `tab02_kontingensi_SEXVAR.csv`,
`tab02_kontingensi_EDUCA.csv`, `tab02_kontingensi_AGEG5YR.csv`,
`gambar1_distribusi_respons.png`, `gambar2_histogram_cacahan.png`,
`gambar3_cacahan_by_sex.png`.
- Sebaran `GENHLTH` (tanpa bobot): Sangat baik 14,75% · Baik 33,53% ·
  Cukup 32,99% · Buruk 14,10% · Sangat buruk 4,62%.
- Deskripsi `MENTHLTH` (dari `tab01b_distribusi_cacahan.csv`): mean 4,407 ·
  median 0 · 59,80% bernilai nol · 6,01% tepat di 30 hari (plafon). Sebut pola
  **heaping**: 80,60% jawaban jatuh di kelipatan 5 (0/5/10/15/20/25/30) — ini
  yang harus menjelaskan mengapa distribusi `MENTHLTH` bergigi-gigi di
  `gambar2_histogram_cacahan.png`, dan sekaligus sebagian penyebab
  overdispersi.
- Semua tabel harus diberi nomor + judul **di atas** tabel, gambar **di bawah**.

**4.2 Uji asosiasi (chi-square)** — dari `tab03_chi_square.csv`.
- SEXVAR: X² = 254,85, df = 4, p < 0,001
- EDUCA: X² = 23.796,72, df = 20, p < 0,001
- AGEG5YR: X² = 7.469,63, df = 48, p < 0,001
- Frekuensi harapan minimum: 8.360,67 (SEXVAR), 17,61 (EDUCA), 839,40 (AGEG5YR) → asumsi terpenuhi.

**4.3 Model multinomial** — dari `tab05_rrr_multinomial.csv`.
- LRT model penuh: X² = 32.286,85, df = 72, p < 0,001 → model penuh secara
  keseluruhan lebih baik daripada model tanpa prediktor.
- Perbandingan model: AIC multinom 1.033.743,50 vs AIC polr 1.037.140 → multinomial lebih baik.
- Uji asumsi proportional odds (`tab05b_uji_proportional_odds.csv`): LRT `polr` vs
  `multinom` X² = 3.504,207, df = 54, p < 0,001 → **asumsi proportional odds
  DILANGGAR**, jadi model ordinal `polr` tidak boleh dipakai; multinomial yang
  dipakai.
- Interpretasi RRR utama (pilih 3–5 yang paling bermakna, bukan semua 76):
  - Pendidikan: RRR "Buruk" pada `EDUCAPerguruan tinggi` = 0,0502 (CI 0,0350–0,0720)
    → pendidikan tinggi menurunkan peluang tercatat "Buruk" ~95% dibanding "Baik".
  - Umur: RRR "Sangat buruk" `AGEG5YR50-54` = 5,3396 (CI 4,7189–6,0419)
    → kelompok 50–54 tahun ~5,3× lebih mungkin tercatat "Sangat buruk" dibanding "Baik".
  - Umur: RRR "Baik"→"Cukup" `AGEG5YR50-54` = 1,3338 (CI 1,2766–1,3935).
  - Jenis kelamin: RRR "Buruk" Perempuan = 1,0469 (CI 1,0252–1,0691) → kecil.
- **Tafsirkan sebagai asosiasi, bukan sebab-akibat** (data cross-sectional).

**4.4 Kecocokan model** — WAJIB jujur (lihat README 11.5):
- Akurasi klasifikasi 0,3786; baseline "always guess modus" = 0,3353 → model hanya
  menang +4,3 poin persen.
- Model **tidak pernah** memprediksi "Sangat baik"/"Sangat buruk" → jelaskan
  penyebabnya (kategori tenggelam di balik "Baik"/"Cukup"), jangan sajikan
  `tab06_klasifikasi.csv` apa adanya.
- Pseudo-R² McFadden 0,0303 → explainance terbatas; bergantung pada ukuran efek.

**4.5 Model cacahan (NB)** — dari `tab04_irr_binomial_negatif.csv` (sampel
  50.000), `tab04b_irr_nb_data_penuh.csv` (data penuh),
  `tab04c_uji_overdispersi_nb.csv`, `tab04d_perbandingan_model_cacahan.csv`,
  `tab09_gof_nb.csv`, `tab10_struktur_nol_nb.csv`.
- Overdispersi terkonfirmasi: rasio var/mean = 15,75; Poisson deviance/df 10,636;
  Pearson 15,624 → asumsi Poisson tidak terpenuhi. Setelah NB: deviance/df 0,789
  dan Pearson 0,760.
  (Catatan: dispersi Pearson harus diminta eksplisit lewat
  `residuals(m, type="pearson")`. `residuals(m)` default adalah residu
  **deviance** (jadi angkanya sama dengan deviance/df 10,636), dan
  `m$residuals` menyimpan residu mentah (y − mu) yang kalau langsung
  dikuadratkan memberi angka 1,745 — kelihatan "overdispersi modest" padahal
  jauh lebih besar. Dispersion yang benar: `sum((y-mu)^2/mu)/df` = 15,624.)
- LRT Poisson vs NB: X² = 404.492,944, df = 1, p < 2,2e-16 → NB lebih baik.
  AIC turun dari 607.431,52 (Poisson) ke 202.940,57 (NB).
- Theta NB = 0,1731 dengan 95% CI **0,1700–0,1761** (profile likelihood, theta
  benar-benar dikunci, batas CI dicari sebagai akar likelihood sejati di kedua
  sisi pada data yang sama dengan model). CI-nya seluruhnya di bawah 1 →
  dispersi masih tersisa, jangan diklaim "hampir hilang".
- Vuong NB vs ZINB: z = −27,62 (raw), −27,58 (AIC-corrected), −27,42
  (BIC-corrected), semua p < 2,2e-16 → ZINB lebih baik (AIC 200.005,41 vs
  202.940,57; theta ZINB 0,8096), **tapi** asumsi "komponen nol independen dari
  prediktor" tidak terpenuhi bersih (proporsi nol naik 34,80% → 79,42% menurut
  umur) → wajib jadi catatan keterbatasan.
- Data penuh (n = 371.923): theta 0,1736, AIC 1.510.604, Pearson χ²/df 0,761.
- IRR contoh (sampel 50.000): `SEXVARPerempuan` = 1,4703 (CI 1,4079–1,5354);
  pada data penuh = 1,4619 (CI 1,4389–1,4853) → perempuan melaporkan lebih
  banyak hari kesehatan mental buruk. Arah efek sama di keduanya.
- Kesesuaian model (GOF per desil prediksi, `tab09_gof_nb.csv`): rasio
  observasi/harapan 0,9602–1,0500 → semua desil dalam ±5%, tidak ada penyimpangan
  berarti.
- Struktur nol (`tab10_struktur_nol_nb.csv`): observasi 59,80% vs implikasi NB
  57,82% (selisih −1,98 pp). Per EDUCA: 57,18% (SMP) – 69,82% (Tidak sekolah,
  n = 381); per SEXVAR: 65,66% (pria) vs 54,26% (perempuan).

**4.6 Analisis sensitivitas bobot survei** — dari `tab07_proporsi_berbobot.csv`,
`tab08_perbandingan_bobot.csv`.
- Proporsi berbobot: Baik 31,93% (CI 31,60–32,27) vs tanpa bobot 33,53% → selisih 1,6 pp.
- "Sangat baik" 15,87% berbobot vs 14,75% tanpa bobot → +1,12 pp.
- RRR arah efek konsisten antara model berbobot dan tanpa bobot (lihat
  `tab08_perbandingan_bobot.csv`).
- Jelaskan kenapa CI berbobot sempit (±0,34 pp): varians berbasis desain berlapis.

**4.7 Pembahasan** — bukan mengulang angka. Jawab:
- Apakah temuan sesuai teori/riset terdahulu? Kenapa demikian?
- Mengapa pendidikan efeknya paling kuat pada kategori "Buruk"/"Sangat buruk"?
- Mengapa umur berperan menonjol pada "Sangat buruk" sementara jenis kelamin hampir tidak?
- Mengapa akurasi model rendah meskipun LRT signifikan? (jawab: dataset besar, efek lemah, model linear-ish)
- Konteks kebijakan.

---

## Bab V — Kesimpulan dan Saran

**5.1 Kesimpulan** — 3–5 butir, masing-masing LANGSUNG menjawab rumusan masalah.
- Angka di sini harus konsisten dengan Bab IV.
- Tidak boleh overstated (model menjelaskan sedikit).

**5.2 Saran** — pisahkan: saran untuk kebijakan/mitigasi (dari temuan) dan
saran untuk penelitian lanjutan (mis. analisis data berpanel, perolehan data
replicate weight, model ordinal dengan uji asumsi).

**5.3 Keterbatasan penelitian** — sudah teridentifikasi:
- Survei telepon (cakupan), self-report (recall & social desirability bias).
- Cross-sectional → tidak bisa menyimpulkan kausalitas.
- Bobot survei & absennya replicate weight.
- Batas atas 30 hari pada `MENTHLTH` → semua model cacahan adalah pendekatan.
- Model dengan explainance rendah.
- Kategori ekstrem tidak terprediksi.

---

## Daftar Pustaka

- Min. 5 artikel jurnal + buku metode. Satu gaya sitasi konsisten (APA/MLA).
- **Hanya sitasi yang sudah dibaca.**
- Sumber data: CDC BRFSS 2023 (sitasi lengkap di `dataset.md` §5).

## Lampiran

- Lampiran 1: cuplikan data → `output/tables/tab00_cuplikan_data_100baris.csv`
- Lampiran 2: kode R → `R/analisis_kategorik.R` (satu skrip untuk seluruh pipeline)
- Lampiran 3: keluaran software → `output/tables/*.csv`, `output/figures/*.png`
- Lampiran 4: `output/sessionInfo.txt` (reproducibility)
- Lampiran 5: pembagian kontribusi anggota

---

## Daftar Periksa Sebelum Unggah

- [ ] Semua tabel bernomor, judul di atas tabel; gambar judul di bawah gambar
- [ ] Semua tabel & gambar **disebut dalam teks** dan diinterpretasikan
- [ ] Persamaan bernomor
- [ ] Tidak ada angka yang tidak berasal dari output R
- [ ] Tabel klasifikasi (`tab06_klasifikasi.csv`, bacaan README 11.5) disertai
      penjelasan 2 kategori bernilai 0
- [ ] FEKS: Bab IV menyebut CI berbobot berasal dari desain, BUKAN replicate weight
- [ ] FEKS: bagian NB menyebut bahwa CI IRR dihitung **Wald dari vcov()**, bukan
      `confint()` (profile likelihood) — alasannya bottleneck waktu di 371.923 baris
- [ ] FEKS: theta NB disajikan lengkap dengan CI (0,1700–0,1761), bukan theta saja
- [ ] FEKS: jika memakai ZINB, disclaimer bahwa asumsi "komponen nol
      independen prediktor" tidak terpenuhi bersih
- [ ] Margin 3 cm kiri, 2,5 cm atas/kanan/bawah; Times New Roman/Arial 12; spasi 1,5
- [ ] ≥ 20 halaman
- [ ] Nama berkas: `Kelas_NamaKelompok_Laporan.pdf`
