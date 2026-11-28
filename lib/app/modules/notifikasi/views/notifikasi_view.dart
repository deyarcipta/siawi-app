import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:siawi_app/app/data/api_service.dart';
import 'package:siawi_app/app/data/pkl_service.dart';
import 'package:siawi_app/app/modules/absensi/views/absensi_view.dart';
import 'package:siawi_app/app/modules/informasi/views/informasi_view.dart';
import 'package:siawi_app/app/modules/kejuruan/views/kejuruan_view.dart';
import 'package:siawi_app/app/modules/pengajuan_pkl/views/pkl_main_view.dart';
import 'package:siawi_app/app/modules/point_siswa/views/point_siswa_view.dart';
import 'package:siawi_app/app/modules/tagihan/views/tagihan_view.dart';
import 'package:siawi_app/utils/colors.dart';

class _NotifItem {
  final String id;
  final String category; // pengumuman, presensi, poin, kejuruan, tagihan
  final String title;
  final String body;
  final String timeLabel;
  final IconData icon;
  final Color color;
  final Color bgColor;
  bool isRead;

  _NotifItem({
    required this.id,
    required this.category,
    required this.title,
    required this.body,
    required this.timeLabel,
    required this.icon,
    required this.color,
    required this.bgColor,
    this.isRead = false,
  });
}

class NotifikasiView extends StatefulWidget {
  final VoidCallback signOut;
  final String? idSiswa;

  const NotifikasiView(this.signOut, {super.key, this.idSiswa});

  /// Cek cepat apakah ada notifikasi baru yang belum dibaca untuk indikator badge lonceng
  static Future<bool> hasUnreadNotifications({String? idSiswa}) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final effectiveId = idSiswa ?? prefs.getString('idSiswa') ?? '';
      if (effectiveId.isEmpty) return false;

      final readIds =
          (prefs.getStringList('read_notif_ids_$effectiveId') ?? []).toSet();

      // 1. Cek pengumuman terbaru
      try {
        final infoRes = await ApiService.get('/informasi', silent: true);
        if (infoRes != null && infoRes['data'] is List && (infoRes['data'] as List).isNotEmpty) {
          final first = (infoRes['data'] as List).first;
          final latestId = 'info_${first['id'] ?? first['informasi'] ?? ''}';
          if (!readIds.contains(latestId)) return true;
        }
      } catch (_) {}

      // 2. Cek pengingat SPP awal bulan (tanggal 1 - 10)
      final now = DateTime.now();
      if (now.day <= 10) {
        final sppId = 'spp_${now.year}_${now.month}';
        if (!readIds.contains(sppId)) return true;
      }

      return false;
    } catch (_) {
      return false;
    }
  }

  @override
  State<NotifikasiView> createState() => _NotifikasiViewState();
}

class _NotifikasiViewState extends State<NotifikasiView> {
  bool _isLoading = true;
  String _selectedFilter = 'Semua';
  String _idSiswa = '';
  String _role = 'siswa';
  List<_NotifItem> _items = [];
  Set<String> _readIds = {};

  final List<String> _filters = const [
    'Semua',
    'Pengumuman',
    'Presensi',
    'Akademik',
    'Keuangan',
  ];

  @override
  void initState() {
    super.initState();
    _loadNotifications();
  }

  Future<void> _loadNotifications({bool forceRefresh = false}) async {
    if (mounted) setState(() => _isLoading = true);

    final prefs = await SharedPreferences.getInstance();
    _idSiswa = widget.idSiswa ?? prefs.getString('idSiswa') ?? '';
    _role = prefs.getString('role') ?? 'siswa';
    _readIds = (prefs.getStringList('read_notif_ids_$_idSiswa') ?? []).toSet();

    final List<_NotifItem> collected = [];
    final now = DateTime.now();

    // 1. Pengingat Cek SPP Awal Bulan (Tanggal 1 - 10)
    if (now.day <= 10) {
      const bulanNames = [
        'Januari', 'Februari', 'Maret', 'April', 'Mei', 'Juni',
        'Juli', 'Agustus', 'September', 'Oktober', 'November', 'Desember'
      ];
      final bulanIni = bulanNames[now.month - 1];
      final sppId = 'spp_${now.year}_${now.month}';
      collected.add(
        _NotifItem(
          id: sppId,
          category: 'tagihan',
          title: 'Pengingat Cek Tagihan SPP $bulanIni',
          body: _role == 'orang_tua'
              ? 'Memasuki awal bulan $bulanIni ${now.year}. Ketuk untuk memeriksa status & rincian tagihan SPP ananda.'
              : 'Memasuki awal bulan $bulanIni ${now.year}. Ketuk untuk memeriksa status tagihan SPP Anda.',
          timeLabel: 'Bulan Ini',
          icon: Icons.account_balance_wallet_rounded,
          color: const Color(0xFFD97706),
          bgColor: const Color(0xFFFEF3C7),
          isRead: _readIds.contains(sppId),
        ),
      );
    }

    // Jalankan fetch API secara paralel agar cepat
    await Future.wait([
      _fetchPengumumanNotif(collected, forceRefresh: forceRefresh),
      if (_idSiswa.isNotEmpty) _fetchPresensiNotif(collected, forceRefresh: forceRefresh),
      if (_idSiswa.isNotEmpty) _fetchPoinNotif(collected, forceRefresh: forceRefresh),
      if (_idSiswa.isNotEmpty) _fetchKejuruanNotif(collected, forceRefresh: forceRefresh),
    ]);

    if (mounted) {
      setState(() {
        _items = collected;
        _isLoading = false;
      });
    }
  }

  Future<void> _fetchPengumumanNotif(
    List<_NotifItem> collected, {
    bool forceRefresh = false,
  }) async {
    try {
      final res = await ApiService.get(
        '/informasi',
        forceRefresh: forceRefresh,
        silent: true,
      );
      if (res != null && res['data'] is List) {
        final List list = res['data'];
        for (final item in list.take(5)) {
          final map = Map<String, dynamic>.from(item);
          final id = 'info_${map['id'] ?? map['informasi'] ?? ''}';
          final judul = map['informasi']?.toString().trim() ?? 'Pengumuman Sekolah';
          final ket = map['ket_informasi']?.toString().trim() ??
              'Ketuk untuk melihat detail pengumuman sekolah.';
          final hari = map['hari']?.toString().trim() ?? '';
          final tgl = map['tanggal']?.toString().trim() ?? '';
          final timeStr = [hari, tgl].where((e) => e.isNotEmpty && e != 'null').join(', ');

          collected.add(
            _NotifItem(
              id: id,
              category: 'pengumuman',
              title: judul,
              body: ket,
              timeLabel: timeStr.isNotEmpty ? timeStr : 'Pengumuman',
              icon: Icons.campaign_rounded,
              color: const Color(0xFF4F46E5),
              bgColor: const Color(0xFFEEF2FF),
              isRead: _readIds.contains(id),
            ),
          );
        }
      }
    } catch (_) {}
  }

  Future<void> _fetchPresensiNotif(
    List<_NotifItem> collected, {
    bool forceRefresh = false,
  }) async {
    final now = DateTime.now();
    final todayKey = '${now.year}-${now.month}-${now.day}';

    // Cek status PKL dulu
    try {
      final pklData = await PklService.getStatusPresensi(_idSiswa);
      if (pklData != null && pklData['is_pkl_active'] == true) {
        final sudahMasuk = pklData['sudah_masuk'] == true ||
            (pklData['jam_masuk'] != null && pklData['jam_masuk'].toString().isNotEmpty);
        final sudahPulang = pklData['sudah_pulang'] == true ||
            (pklData['jam_pulang'] != null && pklData['jam_pulang'].toString().isNotEmpty);
        final namaDudi = pklData['nama_perusahaan']?.toString() ?? 'Lokasi PKL';

        String title;
        String body;
        Color color;
        Color bg;

        if (!sudahMasuk) {
          title = 'Presensi Masuk PKL Belum Tercatat';
          body = _role == 'orang_tua'
              ? 'Ananda belum melakukan presensi masuk di $namaDudi hari ini.'
              : 'Anda belum melakukan presensi masuk di $namaDudi hari ini. Ketuk untuk presensi.';
          color = const Color(0xFFEA580C);
          bg = const Color(0xFFFFEDD5);
        } else if (!sudahPulang) {
          title = 'Presensi Masuk PKL Tercatat';
          body = 'Masuk di $namaDudi sudah tercatat. Jangan lupa presensi pulang saat selesai.';
          color = const Color(0xFF0284C7);
          bg = const Color(0xFFE0F2FE);
        } else {
          title = 'Presensi PKL Hari Ini Lengkap';
          body = 'Presensi masuk & pulang di $namaDudi hari ini sudah selesai tercatat.';
          color = const Color(0xFF059669);
          bg = const Color(0xFFD1FAE5);
        }

        final notifId = 'pkl_${todayKey}_${sudahMasuk}_$sudahPulang';
        collected.add(
          _NotifItem(
            id: notifId,
            category: 'presensi_pkl',
            title: title,
            body: body,
            timeLabel: 'Hari Ini',
            icon: Icons.business_center_rounded,
            color: color,
            bgColor: bg,
            isRead: _readIds.contains(notifId),
          ),
        );
        return;
      }
    } catch (_) {}

    // Jika tidak sedang PKL aktif, cek presensi sekolah
    try {
      final res = await ApiService.get(
        '/absensi/$_idSiswa',
        forceRefresh: forceRefresh,
        silent: true,
      );
      if (res != null && res['data'] is List && (res['data'] as List).isNotEmpty) {
        final latest = Map<String, dynamic>.from((res['data'] as List).first);
        final status = (latest['status'] ?? latest['keterangan'] ?? 'Hadir').toString();
        final tanggal = (latest['tanggal'] ?? latest['tgl'] ?? '').toString();
        final notifId = 'absen_${tanggal}_$status';

        final lower = status.toLowerCase();
        final bool isAlert = lower.contains('alfa') ||
            lower.contains('alpha') ||
            lower.contains('terlambat');

        collected.add(
          _NotifItem(
            id: notifId,
            category: 'presensi',
            title: 'Status Presensi Terbaru: $status',
            body: _role == 'orang_tua'
                ? 'Catatan kehadiran terbaru ananda pada $tanggal berstatus "$status". Ketuk untuk riwayat lengkap.'
                : 'Catatan kehadiran terbaru Anda pada $tanggal berstatus "$status". Ketuk untuk riwayat lengkap.',
            timeLabel: tanggal.isNotEmpty ? tanggal : 'Terbaru',
            icon: isAlert ? Icons.warning_amber_rounded : Icons.fingerprint_rounded,
            color: isAlert ? const Color(0xFFDC2626) : const Color(0xFF059669),
            bgColor: isAlert ? const Color(0xFFFEE2E2) : const Color(0xFFD1FAE5),
            isRead: _readIds.contains(notifId),
          ),
        );
      }
    } catch (_) {}
  }

  Future<void> _fetchPoinNotif(
    List<_NotifItem> collected, {
    bool forceRefresh = false,
  }) async {
    try {
      final res = await ApiService.get(
        '/point/$_idSiswa',
        forceRefresh: forceRefresh,
        silent: true,
      );
      if (res != null && res['data'] is List && (res['data'] as List).isNotEmpty) {
        final totalSkor = res['totalSkor']?.toString() ?? '0';
        final latest = Map<String, dynamic>.from((res['data'] as List).first);
        final ket = (latest['nama_pelanggaran'] ??
                latest['keterangan'] ??
                latest['point'] ??
                'Catatan kedisiplinan')
            .toString();
        final tgl = (latest['tanggal'] ?? latest['created_at'] ?? '').toString();
        final shortDate = tgl.length >= 10 ? tgl.substring(0, 10) : tgl;
        final notifId = 'poin_${shortDate}_${totalSkor}_${ket.hashCode}';

        collected.add(
          _NotifItem(
            id: notifId,
            category: 'poin',
            title: 'Catatan Poin Kedisiplinan (Total: $totalSkor)',
            body: '$ket. Ketuk untuk melihat rincian poin kedisiplinan.',
            timeLabel: shortDate.isNotEmpty ? shortDate : 'Kedisiplinan',
            icon: Icons.military_tech_rounded,
            color: const Color(0xFFE11D48),
            bgColor: const Color(0xFFFFE4E6),
            isRead: _readIds.contains(notifId),
          ),
        );
      }
    } catch (_) {}
  }

  Future<void> _fetchKejuruanNotif(
    List<_NotifItem> collected, {
    bool forceRefresh = false,
  }) async {
    try {
      final res = await ApiService.get(
        '/kejuruan/nilai/$_idSiswa',
        forceRefresh: forceRefresh,
        silent: true,
      );
      if (res != null && res['success'] == true && res['data'] is List) {
        final List list = res['data'];
        int remedialCount = 0;
        for (final item in list) {
          final m = Map<String, dynamic>.from(item);
          final penilaian = m['penilaian'] is Map ? m['penilaian'] : {};
          final double kkm = double.tryParse(
                  (m['kkm'] ?? penilaian['kkm_saat_penilaian'] ?? penilaian['kkm'] ?? '75')
                      .toString()) ??
              75.0;
          final double nilaiAkhir = double.tryParse(
                  m['nilai_akhir']?.toString() ?? m['nilai']?.toString() ?? '0') ??
              0.0;
          final bool perluRemedial = m['perlu_remedial'] == true ||
              m['status_kompetensi'] == 'belum_kompeten' ||
              nilaiAkhir < kkm;
          if (perluRemedial) remedialCount++;
        }

        if (remedialCount > 0) {
          final notifId = 'kejuruan_rem_$remedialCount';
          collected.add(
            _NotifItem(
              id: notifId,
              category: 'kejuruan',
              title: 'Perhatian Remedial Praktik Kejuruan',
              body: _role == 'orang_tua'
                  ? 'Terdapat $remedialCount penilaian praktik ananda yang memerlukan remedial. Ketuk untuk detail.'
                  : 'Terdapat $remedialCount penilaian praktik yang perlu remedial. Ketuk untuk melihat detail.',
              timeLabel: 'Kejuruan',
              icon: Icons.precision_manufacturing_rounded,
              color: const Color(0xFF7C3AED),
              bgColor: const Color(0xFFEDE9FE),
              isRead: _readIds.contains(notifId),
            ),
          );
        }
      }
    } catch (_) {}
  }

  Future<void> _markAsRead(String id) async {
    if (_readIds.contains(id)) return;
    _readIds.add(id);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList('read_notif_ids_$_idSiswa', _readIds.toList());
    if (mounted) {
      setState(() {
        for (final item in _items) {
          if (item.id == id) item.isRead = true;
        }
      });
    }
  }

  Future<void> _markAllAsRead() async {
    for (final item in _items) {
      _readIds.add(item.id);
      item.isRead = true;
    }
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList('read_notif_ids_$_idSiswa', _readIds.toList());
    if (mounted) {
      setState(() {});
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Semua notifikasi telah ditandai dibaca'),
          duration: Duration(seconds: 2),
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  void _onTapItem(_NotifItem item) {
    _markAsRead(item.id);

    Widget destination;
    switch (item.category) {
      case 'pengumuman':
        destination = InformasiView(widget.signOut);
        break;
      case 'presensi_pkl':
        destination = PklMainView(widget.signOut);
        break;
      case 'presensi':
        destination = AbsensiView(widget.signOut);
        break;
      case 'poin':
        destination = PointSiswaView(widget.signOut);
        break;
      case 'kejuruan':
        destination = KejuruanView(signOut: widget.signOut, idSiswa: _idSiswa);
        break;
      case 'tagihan':
        destination = TagihanView(widget.signOut);
        break;
      default:
        destination = InformasiView(widget.signOut);
    }

    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => destination),
    );
  }

  List<_NotifItem> get _filteredItems {
    if (_selectedFilter == 'Semua') return _items;
    if (_selectedFilter == 'Pengumuman') {
      return _items.where((i) => i.category == 'pengumuman').toList();
    }
    if (_selectedFilter == 'Presensi') {
      return _items
          .where((i) => i.category == 'presensi' || i.category == 'presensi_pkl')
          .toList();
    }
    if (_selectedFilter == 'Akademik') {
      return _items
          .where((i) => i.category == 'poin' || i.category == 'kejuruan')
          .toList();
    }
    if (_selectedFilter == 'Keuangan') {
      return _items.where((i) => i.category == 'tagihan').toList();
    }
    return _items;
  }

  @override
  Widget build(BuildContext context) {
    final unreadCount = _items.where((e) => !e.isRead).length;
    final visibleItems = _filteredItems;

    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      appBar: AppBar(
        backgroundColor: AppColors.mainColor,
        elevation: 0,
        centerTitle: true,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new_rounded,
              color: Colors.white, size: 20),
          onPressed: () => Navigator.of(context).maybePop(true),
        ),
        title: const Text(
          'Pusat Notifikasi',
          style: TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.w800,
            fontSize: 18,
          ),
        ),
        actions: [
          if (unreadCount > 0)
            IconButton(
              tooltip: 'Tandai semua dibaca',
              icon: const Icon(Icons.done_all_rounded, color: Colors.white),
              onPressed: _markAllAsRead,
            ),
        ],
      ),
      body: Column(
        children: [
          // Filter Chips Bar
          Container(
            color: Colors.white,
            padding: const EdgeInsets.symmetric(vertical: 10),
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              physics: const BouncingScrollPhysics(),
              padding: const EdgeInsets.symmetric(horizontal: 14),
              child: Row(
                children: _filters.map((filter) {
                  final selected = _selectedFilter == filter;
                  return Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ChoiceChip(
                      label: Text(
                        filter,
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: selected ? Colors.white : const Color(0xFF475569),
                        ),
                      ),
                      selected: selected,
                      selectedColor: AppColors.mainColor,
                      backgroundColor: const Color(0xFFF1F5F9),
                      side: BorderSide.none,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(20),
                      ),
                      onSelected: (_) {
                        setState(() => _selectedFilter = filter);
                      },
                    ),
                  );
                }).toList(),
              ),
            ),
          ),

          const Divider(height: 1, color: Color(0xFFE2E8F0)),

          // Notification List
          Expanded(
            child: _isLoading
                ? const Center(child: CircularProgressIndicator())
                : RefreshIndicator(
                    onRefresh: () => _loadNotifications(forceRefresh: true),
                    child: visibleItems.isEmpty
                        ? ListView(
                            physics: const AlwaysScrollableScrollPhysics(),
                            children: [
                              SizedBox(
                                height: MediaQuery.of(context).size.height * 0.55,
                                child: Column(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    Container(
                                      width: 72,
                                      height: 72,
                                      decoration: BoxDecoration(
                                        color: const Color(0xFFEEF2FF),
                                        shape: BoxShape.circle,
                                      ),
                                      child: Icon(
                                        Icons.notifications_off_outlined,
                                        size: 34,
                                        color: AppColors.mainColor,
                                      ),
                                    ),
                                    const SizedBox(height: 14),
                                    const Text(
                                      'Belum Ada Pemberitahuan',
                                      style: TextStyle(
                                        fontSize: 15,
                                        fontWeight: FontWeight.w800,
                                        color: Color(0xFF1E293B),
                                      ),
                                    ),
                                    const SizedBox(height: 6),
                                    const Padding(
                                      padding: EdgeInsets.symmetric(horizontal: 32),
                                      child: Text(
                                        'Semua informasi pengumuman, presensi, kedisiplinan, dan pengingat akan muncul di sini.',
                                        textAlign: TextAlign.center,
                                        style: TextStyle(
                                          fontSize: 12.5,
                                          color: Color(0xFF64748B),
                                          height: 1.4,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          )
                        : ListView.separated(
                            padding: const EdgeInsets.fromLTRB(14, 14, 14, 24),
                            itemCount: visibleItems.length,
                            separatorBuilder: (_, __) => const SizedBox(height: 10),
                            itemBuilder: (context, index) {
                              final item = visibleItems[index];
                              return Material(
                                color: item.isRead
                                    ? Colors.white
                                    : const Color(0xFFF5F3FF),
                                borderRadius: BorderRadius.circular(16),
                                child: InkWell(
                                  borderRadius: BorderRadius.circular(16),
                                  onTap: () => _onTapItem(item),
                                  child: Container(
                                    padding: const EdgeInsets.all(14),
                                    decoration: BoxDecoration(
                                      borderRadius: BorderRadius.circular(16),
                                      border: Border.all(
                                        color: item.isRead
                                            ? const Color(0xFFE2E8F0)
                                            : AppColors.mainColor
                                                .withValues(alpha: 0.35),
                                        width: 1.1,
                                      ),
                                    ),
                                    child: Row(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Container(
                                          width: 42,
                                          height: 42,
                                          decoration: BoxDecoration(
                                            color: item.bgColor,
                                            borderRadius: BorderRadius.circular(12),
                                          ),
                                          child: Icon(
                                            item.icon,
                                            color: item.color,
                                            size: 22,
                                          ),
                                        ),
                                        const SizedBox(width: 12),
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                              Row(
                                                children: [
                                                  Expanded(
                                                    child: Text(
                                                      item.title,
                                                      maxLines: 2,
                                                      overflow: TextOverflow.ellipsis,
                                                      style: TextStyle(
                                                        fontSize: 13.5,
                                                        fontWeight: item.isRead
                                                            ? FontWeight.w700
                                                            : FontWeight.w800,
                                                        color:
                                                            const Color(0xFF0F172A),
                                                      ),
                                                    ),
                                                  ),
                                                  if (!item.isRead)
                                                    Container(
                                                      width: 8,
                                                      height: 8,
                                                      margin: const EdgeInsets.only(
                                                          left: 6),
                                                      decoration: const BoxDecoration(
                                                        color: Color(0xFFEF4444),
                                                        shape: BoxShape.circle,
                                                      ),
                                                    ),
                                                ],
                                              ),
                                              const SizedBox(height: 4),
                                              Text(
                                                item.body,
                                                maxLines: 3,
                                                overflow: TextOverflow.ellipsis,
                                                style: const TextStyle(
                                                  fontSize: 12,
                                                  color: Color(0xFF475569),
                                                  height: 1.35,
                                                ),
                                              ),
                                              const SizedBox(height: 6),
                                              Text(
                                                item.timeLabel,
                                                style: const TextStyle(
                                                  fontSize: 11,
                                                  fontWeight: FontWeight.w600,
                                                  color: Color(0xFF94A3B8),
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              );
                            },
                          ),
                  ),
          ),
        ],
      ),
    );
  }
}
