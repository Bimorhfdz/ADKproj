# sprint.md — Project Laporan Analisis Data Kategorik

Deadline: **Minggu, 6 Desember 2026, 23.59** (upload via Eldiru). Target aman: selesai Sabtu 5 Desember malam.
Data: BRFSS 2023 (lihat `dataset.md`). Cara kerja R: lihat `tutorial.md`.

## Aturan yang tidak boleh dilanggar (dari instruksi dosen)
- Data harus asli dan bersumber jelas, bukan salinan Kaggle.
- Syntax/kode wajib disertakan (berkas terpisah .R) agar bisa direproduksi.
- Penggunaan AI hanya untuk membantu memahami materi atau memperbaiki tulisan. DILARANG menyalin (copy-paste) hasil AI ke laporan. Setiap bagian harus dipahami, diverifikasi, dan ditulis dengan bahasa sendiri. Anggota bisa diminta menjelaskan isi laporan.
- Seluruh anggota wajib berkontribusi, dan pembagian tugas dicantumkan di laporan.

## Aturan untuk Claude CLI di project ini
- Boleh: menulis dan menjelaskan kode R, memeriksa asumsi, menjelaskan arti output, mengusulkan model.
- Jangan: menulis paragraf laporan untuk disalin. Kalau diminta bantu tulisan, beri kerangka dan poin, lalu kami tulis sendiri.
- Setiap keputusan (variabel, penggabungan kategori, model) harus disertai alasan statistik yang bisa kami jelaskan.
- Jangan mengarang angka, referensi, atau DOI. Semua angka berasal dari output R yang benar-benar dijalankan.

## Rencana per hari
| Tanggal | Target | Keluaran |
|---|---|---|
| Sen 30 Nov | Konfirmasi tema, unduh data, setup R + VSCode, pilih variabel | `data/raw/LLCP2023.XPT`, `dataset.md` bagian 6 terisi |
| Sel 1 Des | Pembersihan data + eksplorasi (frekuensi, kontingensi, grafik, data hilang) | `R/analisis_kategorik.R` (bagian 1–3), tabel/gambar awal |
| Rab 2 Des | Model utama + uji asumsi | bagian 4–5 skrip, output model, OR/RRR + CI |
| Kam 3 Des | Diagnostik, perbandingan model, analisis sensitivitas (bobot survei) | bagian 6–7 skrip, tabel perbandingan |
| Jum 4 Des | Tulis Bab I–III (+ cari 5 jurnal), mulai Bab IV | draf Bab I–III |
| Sab 5 Des | Selesaikan Bab IV–V, abstrak, lampiran, format | draf lengkap PDF |
| Min 6 Des | Cek akhir, penamaan berkas, unggah sebelum sore | `Kelas_NamaKelompok_Laporan.pdf` terunggah |

Bila ada yang tertinggal, tulis Bab I–III boleh dimajukan sambil menunggu analisis.

## Pembagian tugas (isi, dan cantumkan di laporan)
| Anggota | NIM | Tugas |
|---|---|---|
| Bimo Rahman Hafidz | K1D024069 | ______ |
| ______ | ______ | ______ |
| ______ | ______ | ______ |

## Checklist analisis
Status di bawah mencerminkan hasil run nyata; centang berarti sudah ada buktinya di folder, bukan berarti sudah ditulis di laporan.

- [x] Jenis variabel jelas (nominal/ordinal/biner/cacahan) dan alasan metode dipilih dibanding alternatif — README bagian 11.1–11.3 (alasan NB vs Poisson vs ZINB, multinomial vs ordinal)
- [x] Tabel frekuensi, proporsi, kontingensi, dan visualisasi yang informatif — `tab01`, `tab01b`, `tab02_*` (3 berkas), `gambar1_distribusi_respons.png`, `gambar2_histogram_cacahan.png`, `gambar3_cacahan_by_sex.png`
- [x] Data hilang dan kategori jarang ditangani dan dijelaskan — `tab00_data_hilang.csv`; kategori **tidak digabung** karena frekuensinya besar (lihat "Catatan keputusan")
- [ ] Hipotesis, statistik uji, taraf signifikansi, dan keputusan ditulis eksplisit — statistik sudah ada (`tab03_chi_square.csv`, `tab04c_uji_overdispersi_nb.csv` untuk LRT Poisson vs NB), tapi **kalimat hipotesis dan taraf signifikansi harus ditulis kelompok sendiri**
- [x] Asumsi diperiksa: independensi, multikolinearitas, kecukupan data per kategori; overdispersi untuk model cacahan — VIF di bagian 4 skrip; dispersi Pearson & LRT di README 11.2 dan 11.2b
- [x] Ukuran efek (RR ratio / odds ratio / IRR) beserta selang confidence, bukan hanya p-value — datanya sudah lengkap: IRR NB + CI (Wald) di `tab04` (50.000 baris) dan `tab04b` (data penuh), RRR multinomial + CI di `tab05`; tinggal ditulis interpretasinya
- [x] Evaluasi kecocokan model (LRT, AIC/BIC, pseudo R², akurasi klasifikasi atau residual) — LRT model penuh p<0,001; AIC polr 1.037.140 vs multinom 1.033.743,50; pseudo-R² McFadden 0,0303; akurasi 0,3786 (lihat README 11.5 soal keterbatasannya); untuk model cacahan: LRT Poisson vs NB, Vuong NB vs ZINB, GOF per desil (`tab09`), dan struktur nol (`tab10`)
- [ ] Interpretasi dalam konteks tema, bedakan asosiasi dari sebab-akibat — **tema belum ditentukan kelompok**
- [x] Keterbatasan: survei telepon, data self-report, bobot survei, batas 30 hari pada variabel cacahan — sudah teridentifikasi; lihat README bagian 11.3 dan 11.6

## Checklist laporan (format wajib)
- [ ] Halaman judul: judul, mata kuliah, nama kelompok, nama dan NIM anggota, prodi, institusi, tahun
- [ ] Abstrak maksimal 200 kata
- [ ] Bab I Pendahuluan, Bab II Landasan Teori, Bab III Data dan Metodologi, Bab IV Hasil dan Pembahasan, Bab V Kesimpulan dan Saran
- [ ] Daftar pustaka: minimal 5 artikel jurnal, satu gaya sitasi konsisten (mis. APA)
- [ ] Lampiran: cuplikan data (`tab00_cuplikan_data_100baris.csv`), kode (`R/analisis_kategorik.R`), output software (`output/tables/`, `output/figures/`), pembagian kontribusi
- [ ] A4; margin kiri 3 cm, atas/kanan/bawah 2,5 cm
- [ ] Times New Roman atau Arial 12 pt, spasi 1,5, rata kiri-kanan
- [ ] Minimal 20 halaman
- [ ] Tabel: nomor dan judul di atas. Gambar: nomor dan judul di bawah. Semua dirujuk dalam teks dan diinterpretasikan
- [ ] Persamaan memakai equation editor dan bernomor
- [ ] Format PDF; kode dan data di berkas terpisah (.R, .csv)
- [ ] Nama berkas: `Kelas_NamaKelompok_Laporan.pdf`

## Struktur folder project
```
project-kategorik/
├── sprint.md
├── tutorial.md
├── dataset.md
├── README.md
├── data/
│   ├── raw/        # LLCP2023.XPT (jangan diubah)
│   └── clean/      # hasil olahan
├── R/
│   └── analisis_kategorik.R   # SATU skrip untuk seluruh pipeline
├── output/
│   ├── tables/
│   └── figures/
└── laporan/
```

> Catatan: seluruh analisis ada di **satu** skrip `R/analisis_kategorik.R`
> (sesuai instruksi: syntax wajib berupa berkas .R terpisah agar bisa
> direproduksi). Skrip punya dua mode: `MODE <- "full"` (pipeline utuh dari
> XPT, ~30–45 menit) dan `MODE <- "nb"` (hanya evaluasi binomial negatif
> dari data bersih, ~70 detik). Detail cara menjalankan ada di README.

## Catatan keputusan (isi saat bekerja)
Isi di bawah memuat keputusan teknis yang **sudah tertanam di `R/analisis_kategorik.R`** sehingga bisa langsung dirujuk saat menulis. Yang masih menjadi keputusan kelompok ditandai `[ ]`.

- Tema: `[ ]` — tentukan dulu tema kelompok; ini menentukan framing Bab I dan kesimpulan Bab V.
- Respons multinomial: `GENHLTH` (status kesehatan umum, 5 kategori ordinal). Alasan: terisi untuk hampir semua responden, definisi di codebook CDC jelas dan kategorinya jelas terurut sehingga bisa dibandingkan dengan model ordinal.
- Respons cacahan (pelengkap): `MENTHLTH` (hari kesehatan mental buruk dalam 30 hari). Alasan: menunjukkan konteks "hari", dipakai sebagai model cacahan (binominal negatif) yang berdiri sendiri, bukan sekadar pelengkap.
- Penggabungan kategori: **tidak ada** pada respons maupun prediktor. Kelima kategori `GENHLTH` dipertahankan apa adanya; frekuensi tiap kategori besar (terlihat di `tab01_frekuensi_respons.csv`: `Sangat buruk` 4,62%, `Sangat baik` 14,75%, `Buruk` 14,10%, `Baik` 33,53%, `Cukup` 32,99%), sehingga tidak ada kategori yang perlu digabung demi kestabilan estimasi. `EDUCA` juga dipakai apa adanya (6 tingkat, dengan "Tidak sekolah" sebagai acuan otomatis).
- Prediktor: `SEXVAR` (jenis kelamin), `EDUCA` (pendidikan), `AGEG5YR` (kelompok umur 5 tahun). Alasan: tersedia untuk hampir semua responden, hubungannya dengan status kesehatan substantif jelas, dan multikolinearitas sudah diperiksa dengan `car::vif` (bagian 4 skrip).
- Model akhir (respons multinomial): **multinomial logit** (`nnet::multinom`), kategori acuan `Baik`. Alasan: asumsi proportional odds pada data ordinal hasil survei sulit dipertahankan; perbandingan dengan `MASS::polr` sudah dilakukan di bagian 5 skrip. Catatan teknis: `polr` membaca `levels(y)` sebagai **skala ordinal kumulatif**, jadi skrip memberi `polr` salinan respons dengan urutan asli (Sangat baik → Sangat buruk) sebagai faktor `ordered`, sedangkan multinomial memakai `relevel()` supaya "Baik" jadi acuan. Kalau keduanya memakai respons yang sama, skala `polr` terbalik.
- Model pelengkap (respons cacahan): **binominal negatif** (`MASS::glm.nb`). Overdispersi `MENTHLTH` sudah diuji empiris (rasio varian/rata-rata dan uji dispersi Pearson), lihat README bagian 11.2 dan 11.2b. Evaluasi lengkap sudah dijalankan: LRT Poisson vs NB (χ² = 404.493, p < 2,2e-16), CI theta 0,1700–0,1761 (profile likelihood, batas dicari sebagai akar likelihood sejati pada data yang sama dengan model), Vuong NB vs ZINB (z = −27,62, ZINB lebih baik), GOF per desil (rasio 0,960–1,050), dan perbandingan struktur nol (teramati 59,80% vs implikasi NB 57,82%). Catatan: NB dan ZINB harus difit pada data yang sama agar uji Vuong sah — sudah diperbaiki di skrip.
- Analisis sensitivitas: analisis bobot survei dengan `survey::svydesign` di bagian 6 skrip. Alasan: desain BRFSS 2023 berlapis dan berbobot, sehingga asumsi sampel acak sederhana pada model di atas tidak bisa diasumsikan berlaku.
- Catatan: variabel `_INCOMG1`, `_SMOKER3`, `_BMI5CAT` sudah terbaca dan dibersihkan di skrip, tetapi **belum dipakai** sebagai prediktor karena akan membuat model terlalu lebar untuk interpretasi. `[ ]` kelompok memutuskan apakah salah satu mau ditambahkan.
 
