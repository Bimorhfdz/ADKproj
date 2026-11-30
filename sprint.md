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
| Sel 1 Des | Pembersihan data + eksplorasi (frekuensi, kontingensi, grafik, data hilang) | `01_clean.R`, `02_eda.R`, tabel/gambar awal |
| Rab 2 Des | Model utama + uji asumsi | `03_model.R`, output model, OR/RRR + CI |
| Kam 3 Des | Diagnostik, perbandingan model, analisis sensitivitas (bobot survei) | `04_diagnostik.R`, tabel perbandingan |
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
- [ ] Jenis variabel jelas (nominal/ordinal/biner/cacahan) dan alasan metode dipilih dibanding alternatif
- [ ] Tabel frekuensi, proporsi, kontingensi, dan visualisasi yang informatif
- [ ] Data hilang dan kategori jarang ditangani dan dijelaskan
- [ ] Hipotesis, statistik uji, taraf signifikansi, dan keputusan ditulis eksplisit
- [ ] Asumsi diperiksa: independensi, multikolinearitas, kecukupan data per kategori; overdispersi untuk model cacahan
- [ ] Ukuran efek (RR ratio / odds ratio / IRR) beserta selang kepercayaan, bukan hanya p-value
- [ ] Evaluasi kecocokan model (LRT, AIC/BIC, pseudo R², akurasi klasifikasi atau residual)
- [ ] Interpretasi dalam konteks tema, bedakan asosiasi dari sebab-akibat
- [ ] Keterbatasan: survei telepon, data self-report, bobot survei, batas 30 hari pada variabel cacahan

## Checklist laporan (format wajib)
- [ ] Halaman judul: judul, mata kuliah, nama kelompok, nama dan NIM anggota, prodi, institusi, tahun
- [ ] Abstrak maksimal 200 kata
- [ ] Bab I Pendahuluan, Bab II Landasan Teori, Bab III Data dan Metodologi, Bab IV Hasil dan Pembahasan, Bab V Kesimpulan dan Saran
- [ ] Daftar pustaka: minimal 5 artikel jurnal, satu gaya sitasi konsisten (mis. APA)
- [ ] Lampiran: cuplikan data, kode, output software, pembagian kontribusi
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
├── data/
│   ├── raw/        # LLCP2023.XPT (jangan diubah)
│   └── clean/      # hasil olahan
├── R/
│   ├── 00_setup.R
│   ├── 01_clean.R
│   ├── 02_eda.R
│   ├── 03_model.R
│   └── 04_diagnostik.R
├── output/
│   ├── tables/
│   └── figures/
└── laporan/
```

## Catatan keputusan (isi saat bekerja)
- Tema: 
- Respons dan alasan: 
- Penggabungan kategori: 
- Model akhir: 
