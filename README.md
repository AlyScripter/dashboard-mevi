# MEVI Dashboard — Autonomous Electric Vehicle Telemetry & 3D Perception

[![Flutter](https://img.shields.io/badge/Flutter-3.8.1+-02569B?logo=flutter&logoColor=white)](https://flutter.dev)
[![ROS Noetic](https://img.shields.io/badge/ROS-Noetic-22314E?logo=ros&logoColor=white)](http://wiki.ros.org/noetic)
[![Platform](https://img.shields.io/badge/Platform-Windows%20%7C%20Linux%20%7C%20macOS%20%7C%20Android-informational)](https://flutter.dev/multi-platform)
[![License: MIT](https://img.shields.io/badge/License-MIT-yellow.svg)](https://opensource.org/licenses/MIT)

Aplikasi dashboard lintas platform berbasis **Flutter** untuk pemantauan telemetri *real-time*, visualisasi persepsi 3D (**Depth 3D**, **LiDAR 3D BEV**, dan **BEV Driving View**), *sensor fusion* LiDAR–Kamera, streaming kamera stereo **ZED 2i**, navigasi GPS otonom, dan antarmuka kendali pada platform kendaraan listrik otonom **MEVI**.

<p align="center">
  <img src="docs/Tampilan%20Dashboard.png" alt="MEVI Dashboard Preview" width="100%">
</p>

---

## Daftar Isi

- [Fitur Utama & Halaman Aplikasi](#fitur-utama--halaman-aplikasi)
- [Arsitektur Sistem & Alur Pipeline](#arsitektur-sistem--alur-pipeline)
- [Daftar Topik ROS (Pub & Sub)](#daftar-topik-ros-pub--sub)
- [Instalasi & Menjalankan](#instalasi--menjalankan)
- [Mode Pengoperasian](#mode-pengoperasian)
- [Perekaman Data Sensor (CSV Recording)](#perekaman-data-sensor-csv-recording)
- [Troubleshooting](#troubleshooting)
- [Penulis & Lisensi](#penulis--lisensi)

---

## Fitur Utama & Halaman Aplikasi

Dashboard dirancang dengan hierarki visual yang bersih, responsif, dan mendukung **Light Mode** serta **Dark Mode** secara konsisten di seluruh halaman (termasuk widget **Cuaca & Jam real-time** dan kartu **Destinasi**).

| Halaman / Modul | Fitur & Kapabilitas |
| :--- | :--- |
| **Depth 3D (RGB-D Point Cloud & 3D Fusion)** | Visualisasi *point cloud* kamera stereo ZED 2i (`/bev/camcloud`) yang terfusi dengan *bounding box* 3D (`/bev/frame`) dan lintasan *waypoint* dalam koordinat terpadu. Mendukung **3 mode pewarnaan** (**RGB**, **Semantic**, **Height**), toggle layer (**CamCloud**, **Box 3D**, **WP**), pewarnaan box otomatis per kelas dari `/bev/object_style` (`Mobil`, `Orang`, `Motor`, `Sepeda`), serta tombol cepat **POV `BEV \| 3D`** + **Reset POV** (mode BEV tampak atas dengan model 3D ego car MEVI dan mode 3D perspektif dekat). Dilengkapi pembersihan otomatis *stale cache* saat stream terputus. |
| **LiDAR 3D BEV (Point Cloud & 3D Perception)** | Visualisasi *point cloud* LiDAR 360° bersegmentasi 6 kelas (**Unknown**, **Road**, **Vegetation**, **Building**, **Vehicle**, **Person**) dengan palet warna dinamis dari `/bev/class_color_map` dan *bounding box* 3D objek. Mendukung **toggle cepat `BEV \| 3D`** + **Reset POV** (mode BEV tampak atas lengkap dengan cincin jarak, serta mode 3D *chase camera* yang menyembunyikan cincin jarak secara otomatis), banner instruksi navigasi, dan kontrol *voice guidance*. |
| **BEV Driving View (3D ADAS)** | Visualisasi mengemudi 3D bergaya ADAS dengan aset model 3D *high-fidelity* kendaraan MEVI (`.glb`) via *local asset server* (`shelf` / `webview_windows`), poligon jalan dinamis hasil fusi kamera+LiDAR (`/bev/scene`), koridor *waypoint*, toggle **Follow Cam**, konsol transmisi **PRND**, speedometer, indikator baterai/jarak tempuh, serta kontrol **Lights / Power / Hazard**. |
| **Navigasi & Peta** | Peta interaktif berbasis OpenStreetMap / Google Maps dengan kartu pencarian tujuan (*Tentukan Destinasi*), pembuatan rute *waypoint*, estimasi waktu tempuh dengan batas kecepatan operasional (20 km/jam), dan deteksi *destination reached*. |
| **Live Camera Feed** | Streaming video *real-time* kamera **ZED 2i** (RGB) melalui HTTP MJPEG (`web_video_server` port `8080`) terintegrasi dengan kartu informasi & navigasi destinasi. |
| **Data & Trajectory Planning** | Pemantauan grafik telemetri *real-time* (Speedometer, *Steering Angle*, *Cross-Track Error*, *Heading Error*, Baterai, dan IMU 9-DoF), panel **Trajectory Planning** terpadu, serta fitur **CSV Recording** (Manual, Auto, Continuous pada 2–20 Hz). |
| **Settings & Rosbag Playback** | Panel pengaturan sumber data tanpa perlu scroll: pemilihan mode **Live** vs **Rosbag Playback**, konfigurasi **Local ROS Bridge** (`ws://localhost:9090`), pemilihan/unggah folder rosbag, kontrol **Loop Playback**, **Playback Speed** (`0.5x`–`2.0x`), tombol **Play / Stop**, status koneksi interaktif, dan tombol **Reconnect / Save & Apply**. |

---

## Arsitektur Sistem & Alur Pipeline

Sistem komunikasi dan pemrosesan persepsi terbagi menjadi 4 lapisan utama:

```text
[1. KENDARAAN MEVI] ──(ROS Topics)──> [NVIDIA Jetson AGX Xavier]
                                                 │
                           ┌─────────────────────┴─────────────────────┐
                     (rosbag .bag)                               (image topics)
                           │                                           │
                           ▼                                           ▼
        [2. PIPELINE PERSEPSI PYTHON (Fase 1–10)]          [Web Video Server :8080]
        ├─ Fase 1 & 1b : Ekstraksi sinkron & Waypoints                 │
        ├─ Fase 2      : Kalibrasi ekstrinsik 6-DOF LiDAR–ZED          │
        ├─ Fase 3      : Deteksi YOLO-seg & Fusi 3D (--fast3)          │
        ├─ Fase 4 & 5  : Segmentasi LiDAR + Ground-Plane Leveling      │
        ├─ Fase 6 & 6b : Segmentasi jalan kamera + CamCloud RGB-D      │
        ├─ Fase 7–9    : Fusi mask jalan, poligon BEV & road scene     │
        └─ Fase 10     : Streaming real-time via roslibpy              │
                           │                                           │
                           ▼                                           │
              [Rosbridge WebSocket :9090]                              │
                           │ (WebSocket JSON)                          │ (HTTP MJPEG)
                           ▼                                           ▼
        ┌──────────────────────────────────────────────────────────────────┐
        │                 4. MEVI DASHBOARD APP (FLUTTER)                  │
        │  Peta • Kamera • Depth 3D • LiDAR 3D BEV • Data • BEV • Settings │
        └──────────────────────────────────────────────────────────────────┘
```

> **Diagram Arsitektur (Resolusi Tinggi & Vektor):**
> - PNG: [`docs/diagram_arsitektur_mevi.png`](docs/diagram_arsitektur_mevi.png)
> - SVG: [`docs/diagram_drawio_preview.svg`](docs/diagram_drawio_preview.svg)
> - Draw.io (editable): [`docs/diagram_arsitektur_mevi.drawio`](docs/diagram_arsitektur_mevi.drawio)

### Rincian 4 Lapisan Sistem

1. **Physical & Hardware Layer (MEVI):** LiDAR 3D, Kamera Stereo **ZED 2i** (RGB + Depth), IMU Witmotion, RTK-GPS Emlid, dan Odometri yang diakuisisi oleh **NVIDIA Jetson AGX Xavier**.
2. **Perception Pipeline (Python, Fase 1–10):**
   - **Kalibrasi Ekstrinsik 6-DOF RGB-D** (`rig_extrinsics.json`): Menyelaraskan frame LiDAR ke kamera ZED berdasarkan bidang jalan, korespondensi 3D struktur vertikal, dan konsistensi depth objek.
   - **Deteksi & Fusi 3D (`--fast3`)**: Menggabungkan segmentasi *instance* YOLO-seg, depth ZED, dan klaster LiDAR untuk menghasilkan *bounding box* 3D yang stabil beserta konsensus arah (*yaw*).
   - **Ground-Plane Leveling (Fase 5 & 6b)**: Meratakan bidang jalan LiDAR dan *camcloud* secara otomatis ke bidang horizontal `z = 0` agar visualisasi BEV & 3D bebas kemiringan pemasangan sensor.
   - **Fusi Jalan BEV (Fase 6–9)**: Menggabungkan segmentasi jalan kamera (SegFormer) dan LiDAR menjadi poligon area jalan (*drivable area*) untuk tampilan BEV.
3. **Middleware Layer (ROS Noetic):** `rosbridge_websocket` (port `9090`) untuk pertukaran payload JSON real-time dan `web_video_server` (port `8080`) untuk umpan video MJPEG.
4. **Application Layer (Flutter):** Rendering GPU-accelerated untuk *point cloud* 3D & RGB-D, tampilan model 3D kendaraan, peta navigasi interaktif, grafik telemetri, dan perekaman CSV.

---

## Daftar Topik ROS (Pub & Sub)

### 1. Topik Persepsi 3D & BEV (Subscribe)

| Topik ROS | Tipe Data | Keterangan |
| :--- | :--- | :--- |
| `/bev/frame` | `std_msgs/String` (JSON) | Payload utama per frame: `pts` (LiDAR 360° bersegmentasi, *leveled*), `obj` (bounding box 3D + status `L`/`D` + yaw), dan `wp` (jalur waypoint) |
| `/bev/camcloud` | `std_msgs/String` (JSON + Base64) | *Point cloud* RGB-D ZED bersegmentasi (`xyz16_rgb8_cls8`, *leveled*) untuk halaman **Depth 3D** |
| `/bev/scene` | `std_msgs/String` (JSON v4) | Poligon jalan (*drivable area*), lubang rintangan, jarak tepi ego, dan pose ego untuk halaman **BEV** |
| `/bev/class_color_map` | `std_msgs/String` (JSON) | Peta warna kelas semantik LiDAR/CamCloud (`0..5`) |
| `/bev/object_style` | `std_msgs/String` (JSON) | Label dan warna *bounding box* per kelas objek (`Car`, `Person`, `Motorcycle`, `Bicycle`) |

### 2. Topik Telemetri & Sensor (Subscribe)

| Kategori | Topik ROS | Tipe Data | Keterangan |
| :--- | :--- | :--- | :--- |
| **Posisi & Gerak** | `/latitude`, `/longitude` | `std_msgs/Float64` | Koordinat GPS kendaraan |
| | `/velocity`, `/speedometer` | `std_msgs/Float32` | Kecepatan aktual kendaraan (m/s & km/h) |
| | `/sensor/imu`, `/imu`, `/0dataz` | `sensor_msgs/Imu` / `Float32` | Orientasi 9-DoF (Roll, Pitch, Yaw) & akselerasi |
| **Kendali & Error** | `/steering_angle` | `std_msgs/Float32` | Sudut kemudi roda depan (derajat) |
| | `/cte` | `std_msgs/Float32` | *Cross-Track Error* terhadap jalur referensi (meter) |
| | `/heading_error` | `std_msgs/Float32` | Selisih sudut hadap kendaraan (derajat) |
| **Status Kendaraan** | `/battery_percentage` | `std_msgs/Float32` | Daya sisa baterai kendaraan (%) |
| | `/gear_state` | `std_msgs/String` | Status transmisi gigi (`P`, `R`, `N`, `D`) |
| **Sensor Mentah** | `/scan`, `/velodyne_points` | `LaserScan` / `PointCloud2` | Data pemindaian LiDAR 2D / 3D |
| **Keselamatan (CBF)** | `/cbf/status`, `/cbf/barrier_value` | `std_msgs/String` / `Float32` | Status *Control Barrier Function* & margin keselamatan |
| | `/navigation_status` | `std_msgs/String` (JSON) | Status eksekusi navigasi otonom |

### 3. Topik Kamera (HTTP Video Stream Port `8080`)

| Topik Kamera | Tipe Data | Keterangan |
| :--- | :--- | :--- |
| `/zed2i/zed_node/left/image_rect_color` | `sensor_msgs/Image` | Umpan visual kamera depan ZED 2i warna terkalibrasi |
| `/camera/image_raw` | `sensor_msgs/Image` | *Fallback stream* citra kamera onboard |

### 4. Topik Perintah Keluar (Publish)

| Topik ROS | Tipe Data | Keterangan |
| :--- | :--- | :--- |
| `/waypoints_array` | `std_msgs/String` (JSON) | Daftar koordinat *waypoint* rute tujuan dari peta |
| `/destination_coordinate` | `std_msgs/String` (JSON) | Titik koordinat target akhir navigasi |
| `/navigation_command` | `std_msgs/String` | Perintah navigasi (`START`, `STOP`, `PAUSE`) |
| `/cbf/target_waypoint` | `geometry_msgs/Point` | Koordinat target langsung untuk kontroler CBF |
| `/cbf/emergency_stop` | `std_msgs/Bool` | Pemicu rem darurat manual (*Emergency E-Stop*) |
| `/vehicle/control_mode` | `std_msgs/String` | Mode kendali (*Manual* / *Autonomous*) |
| `/vehicle/gear_command` | `std_msgs/String` | Perintah perpindahan gigi dari UI (`P`, `R`, `N`, `D`) |

---

## Instalasi & Menjalankan

### Prasyarat
- **Flutter SDK**: `>= 3.8.1`
- **Dart SDK**: `>= 3.8.1`
- **Docker & Docker Compose** *(opsional, untuk rosbridge & rosbag playback)*
- **ROS Noetic** *(untuk integrasi langsung di Linux / Jetson)*

### Langkah Instalasi

```bash
# 1. Clone repository
git clone https://github.com/AlyScripter/dashboard-mevi.git
cd dashboard-mevi

# 2. Unduh dependensi Flutter
flutter pub get

# 3. Jalankan aplikasi sesuai platform target
flutter run -d windows
# atau di Linux
flutter run -d linux
```

---

## Mode Pengoperasian

Pilih mode koneksi langsung melalui halaman **Settings**:

### 1. Live Mode (Kendaraan Nyata)
1. Hubungkan perangkat dashboard ke jaringan Wi-Fi kendaraan MEVI.
2. Pada **Settings → Connection mode**, pilih **Live** dan masukkan alamat WebSocket Jetson (mis. `ws://192.168.1.100:9090`).
3. Klik **Save & Apply** atau **Reconnect**.

### 2. Rosbag Playback Mode (Data Uji Terproses)
1. Jalankan container ROS Bridge / Web Video Server (Docker) atau script playback:
   ```bash
   cd deployment
   ./start_rosbag.sh
   ```
   *(Atau jalankan streaming hasil pipeline Fase 10: `python -u run_pipeline.py --out <folder_output> --only 10`.)*
2. Pada **Settings → Connection mode**, pilih **Rosbag**, atur **Local ROS Bridge** (`ws://localhost:9090`), pilih folder/file rosbag, atur **Loop playback** & **Speed**, lalu klik **Play**.

### 3. Simulator / Dummy Mode
Untuk pengujian antarmuka tanpa jaringan ROS:
```bash
python3 deployment/simulator/test.py
```

---

## Perekaman Data Sensor (CSV Recording)

1. Buka halaman **Data**.
2. Pilih mode perekaman:
   - **Manual**: Mulai dan hentikan perekaman lewat tombol *Record / Stop*.
   - **Auto (Goal)**: Otomatis merekam saat navigasi aktif hingga mencapai tujuan.
   - **Continuous**: Merekam terus-menerus selama terhubung ke ROS Bridge.
3. Atur frekuensi *sampling* (`2 Hz`, `4 Hz`, `10 Hz`, atau `20 Hz`).
4. Klik **Record** untuk mulai dan **Stop** untuk menyimpan. Lokasi penyimpanan otomatis:
   - **Windows**: `C:\Users\<User>\Documents\MEVI_Recordings\`
   - **Linux**: `~/Documents/MEVI_Recordings/`
   - **Android**: `/storage/emulated/0/Android/data/.../MEVI_Recordings/`

---

## Troubleshooting

| Gejala Masalah | Penyebab Umum | Solusi |
| :--- | :--- | :--- |
| **WebSocket gagal terhubung** | IP/port tidak cocok atau `rosbridge` belum aktif | Pastikan `rosbridge_websocket` aktif di port `9090` dan firewall tidak memblokir koneksi. |
| **Video kamera tidak muncul** | `web_video_server` belum berjalan | Jalankan `rosrun web_video_server web_video_server` pada port `8080` dan pastikan topik kamera aktif. |
| **Model 3D MEVI blank di Windows** | Pembatasan akses `file://` di WebView2/Chromium | Dashboard menggunakan `LocalAssetServerService` (Shelf HTTP lokal). Pastikan port lokal tidak diblokir antivirus. |
| **Depth 3D / LiDAR 3D kosong** | Stream `/bev/camcloud` atau `/bev/frame` belum aktif | Pastikan Fase 10 (`fase10_stream.py`) berjalan dan mengirim topik `/bev/frame` serta `/bev/camcloud`. |
| **GPS tidak bergerak di peta** | Node GPS belum mempublikasikan koordinat | Verifikasi data masuk melalui `rostopic echo /latitude`. |

---

## Penulis & Lisensi

- **Author**: **Muhammad Haidar Aly**
- **GitHub**: [@AlyScripter](https://github.com/AlyScripter)
- **LinkedIn**: [Muhammad Haidar Aly](https://linkedin.com/in/muhammad-haidar-aly)
- **Instagram**: [@alyyyys_](https://instagram.com/alyyyys_)
- **Repository**: [https://github.com/AlyScripter/dashboard-mevi](https://github.com/AlyScripter/dashboard-mevi)

[![GitHub](https://img.shields.io/badge/GitHub-AlyScripter-181717?logo=github&logoColor=white)](https://github.com/AlyScripter)
[![LinkedIn](https://img.shields.io/badge/LinkedIn-Muhammad_Haidar_Aly-0A66C2?logo=linkedin&logoColor=white)](https://linkedin.com/in/muhammad-haidar-aly)
[![Instagram](https://img.shields.io/badge/Instagram-@alyyyys__-E4405F?logo=instagram&logoColor=white)](https://instagram.com/alyyyys_)

Proyek ini dilisensikan di bawah **[MIT License](LICENSE)**.
