import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:siawi_app/app/data/pkl_service.dart';
import 'package:siawi_app/utils/colors.dart';

class PantauanPklOrtuView extends StatefulWidget {
  final String? idSiswa;
  final String? namaSiswa;

  const PantauanPklOrtuView({
    super.key,
    this.idSiswa,
    this.namaSiswa,
  });

  @override
  State<PantauanPklOrtuView> createState() => _PantauanPklOrtuViewState();
}

class _PantauanPklOrtuViewState extends State<PantauanPklOrtuView> {
  bool _isLoading = true;
  String? _effectiveIdSiswa;
  Map<String, dynamic>? _targetData;
  List<dynamic> _riwayatList = [];
  Map<String, dynamic> _ringkasan = {};

  int _selectedMonth = DateTime.now().month;
  int _selectedYear = DateTime.now().year;

  static const List<String> _monthNames = [
    'Januari',
    'Februari',
    'Maret',
    'April',
    'Mei',
    'Juni',
    'Juli',
    'Agustus',
    'September',
    'Oktober',
    'November',
    'Desember',
  ];

  @override
  void initState() {
    super.initState();
    _initAndLoad();
  }

  Future<void> _initAndLoad() async {
    final prefs = await SharedPreferences.getInstance();
    _effectiveIdSiswa = widget.idSiswa ?? prefs.getString('idSiswa');
    await _loadAll();
  }

  Future<void> _loadAll() async {
    if (mounted) setState(() => _isLoading = true);
    if (_effectiveIdSiswa != null && _effectiveIdSiswa!.isNotEmpty) {
      final results = await Future.wait([
        PklService.getStatusPresensi(_effectiveIdSiswa!),
        PklService.getRiwayatPresensi(
          idSiswa: _effectiveIdSiswa!,
          bulan: _selectedMonth,
          tahun: _selectedYear,
        ),
      ]);

      final target = results[0];
      final riwayatRes = results[1];

      if (mounted) {
        setState(() {
          _targetData = target;
          if (riwayatRes != null) {
            _riwayatList =
                riwayatRes['riwayat'] is List ? riwayatRes['riwayat'] : [];
            _ringkasan = riwayatRes['ringkasan'] is Map
                ? Map<String, dynamic>.from(riwayatRes['ringkasan'])
                : {};
          } else {
            _riwayatList = [];
            _ringkasan = {};
          }
          _isLoading = false;
        });
      }
    } else {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _loadRiwayatOnly() async {
    if (_effectiveIdSiswa == null || _effectiveIdSiswa!.isEmpty) return;
    if (mounted) setState(() => _isLoading = true);
    final riwayatRes = await PklService.getRiwayatPresensi(
      idSiswa: _effectiveIdSiswa!,
      bulan: _selectedMonth,
      tahun: _selectedYear,
    );
    if (mounted) {
      setState(() {
        if (riwayatRes != null) {
          _riwayatList =
              riwayatRes['riwayat'] is List ? riwayatRes['riwayat'] : [];
          _ringkasan = riwayatRes['ringkasan'] is Map
              ? Map<String, dynamic>.from(riwayatRes['ringkasan'])
              : {};
        } else {
          _riwayatList = [];
          _ringkasan = {};
        }
        _isLoading = false;
      });
    }
  }

  String _formatJam(dynamic raw, {String fallback = '--:--'}) {
    if (raw == null) return fallback;
    final s = raw.toString().trim();
    if (s.isEmpty || s == 'null' || s == '-') return fallback;
    if (s.length >= 5) return s.substring(0, 5);
    return s;
  }

  void _changeMonth(int delta) {
    int nextMonth = _selectedMonth + delta;
    int nextYear = _selectedYear;
    if (nextMonth > 12) {
      nextMonth = 1;
      nextYear++;
    } else if (nextMonth < 1) {
      nextMonth = 12;
      nextYear--;
    }
    setState(() {
      _selectedMonth = nextMonth;
      _selectedYear = nextYear;
    });
    _loadRiwayatOnly();
  }

  @override
  Widget build(BuildContext context) {
    final per = _targetData?['perusahaan'];
    final presToday = _targetData?['presensi_hari_ini'];
    final bool sudahMasuk = presToday?['sudah_masuk'] == true;
    final bool sudahPulang = presToday?['sudah_pulang'] == true;
    final String statusToday =
        (presToday?['status'] ?? 'belum').toString().toLowerCase();
    final bool isIzinSakit =
        statusToday == 'izin' || statusToday == 'sakit';

    final String namaPerusahaan =
        (per?['nama_perusahaan'] ?? 'Lokasi Penempatan PKL').toString();
    final String alamatPerusahaan =
        (per?['alamat_perusahaan'] ?? '-').toString();

    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      appBar: AppBar(
        backgroundColor: AppColors.mainColor,
        elevation: 0,
        centerTitle: true,
        leading: IconButton(
          icon: const Icon(
            Icons.arrow_back_ios_new_rounded,
            color: Colors.white,
            size: 20,
          ),
          onPressed: () => Navigator.of(context).maybePop(),
        ),
        title: const Text(
          'Pantauan Kehadiran PKL',
          style: TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.w800,
            fontSize: 17.5,
          ),
        ),
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: _loadAll,
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(
                  parent: BouncingScrollPhysics(),
                ),
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
                children: [
                  // 1. Kartu Info Tempat PKL Ananda
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        colors: [Color(0xFF0F766E), Color(0xFF0D9488), Color(0xFF14B8A6)],
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      ),
                      borderRadius: BorderRadius.circular(18),
                      boxShadow: [
                        BoxShadow(
                          color: const Color(0xFF0F766E).withValues(alpha: 0.25),
                          blurRadius: 14,
                          offset: const Offset(0, 6),
                        ),
                      ],
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 9,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: Colors.white.withValues(alpha: 0.18),
                                borderRadius: BorderRadius.circular(20),
                              ),
                              child: const Text(
                                'MODE PANTAUAN ORANG TUA',
                                style: TextStyle(
                                  fontSize: 9.5,
                                  fontWeight: FontWeight.w800,
                                  color: Colors.white,
                                  letterSpacing: 0.5,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        Text(
                          namaPerusahaan,
                          style: const TextStyle(
                            fontSize: 16.5,
                            fontWeight: FontWeight.w800,
                            color: Colors.white,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          alamatPerusahaan,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 12,
                            color: Colors.white.withValues(alpha: 0.88),
                            height: 1.35,
                          ),
                        ),
                        if (widget.namaSiswa != null &&
                            widget.namaSiswa!.isNotEmpty) ...[
                          const Divider(color: Colors.white24, height: 20),
                          Row(
                            children: [
                              const Icon(
                                Icons.person_outline_rounded,
                                size: 15,
                                color: Colors.white70,
                              ),
                              const SizedBox(width: 6),
                              Expanded(
                                child: Text(
                                  'Ananda: ${widget.namaSiswa}',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                    color: Colors.white,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ],
                    ),
                  ),

                  const SizedBox(height: 16),

                  // 2. Kartu Status Presensi PKL Hari Ini
                  Container(
                    padding: const EdgeInsets.all(15),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(color: const Color(0xFFE2E8F0)),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            const Text(
                              'Kehadiran PKL Hari Ini',
                              style: TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w800,
                                color: Color(0xFF0F172A),
                              ),
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: isIzinSakit
                                    ? const Color(0xFFFEF3C7)
                                    : (sudahMasuk
                                        ? const Color(0xFFD1FAE5)
                                        : const Color(0xFFF1F5F9)),
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Text(
                                isIzinSakit
                                    ? statusToday.toUpperCase()
                                    : (sudahPulang
                                        ? 'SELESAI'
                                        : (sudahMasuk
                                            ? 'HADIR'
                                            : 'BELUM ABSEN')),
                                style: TextStyle(
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w800,
                                  color: isIzinSakit
                                      ? const Color(0xFFB45309)
                                      : (sudahMasuk
                                          ? const Color(0xFF047857)
                                          : const Color(0xFF64748B)),
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        Row(
                          children: [
                            Expanded(
                              child: _buildTimeBox(
                                label: 'Jam Masuk',
                                value: sudahMasuk
                                    ? '${_formatJam(presToday?['jam_masuk'])} WIB'
                                    : 'Belum Masuk',
                                active: sudahMasuk,
                                activeColor: const Color(0xFF0D9488),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: _buildTimeBox(
                                label: 'Jam Pulang',
                                value: sudahPulang
                                    ? '${_formatJam(presToday?['jam_pulang'])} WIB'
                                    : 'Belum Pulang',
                                active: sudahPulang,
                                activeColor: const Color(0xFF4F46E5),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 18),

                  // 3. Filter Bulan & Ringkasan Bulanan
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text(
                        'Riwayat Bulanan',
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w800,
                          color: Color(0xFF0F172A),
                        ),
                      ),
                      Container(
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: const Color(0xFFE2E8F0)),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            IconButton(
                              constraints: const BoxConstraints(
                                minWidth: 32,
                                minHeight: 32,
                              ),
                              padding: EdgeInsets.zero,
                              icon: const Icon(
                                Icons.chevron_left_rounded,
                                size: 20,
                              ),
                              onPressed: () => _changeMonth(-1),
                            ),
                            Text(
                              '${_monthNames[_selectedMonth - 1]} $_selectedYear',
                              style: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                color: Color(0xFF1E293B),
                              ),
                            ),
                            IconButton(
                              constraints: const BoxConstraints(
                                minWidth: 32,
                                minHeight: 32,
                              ),
                              padding: EdgeInsets.zero,
                              icon: const Icon(
                                Icons.chevron_right_rounded,
                                size: 20,
                              ),
                              onPressed: () => _changeMonth(1),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),

                  Row(
                    children: [
                      _buildStatBox(
                        label: 'Hadir',
                        value: '${_ringkasan['hadir'] ?? 0}',
                        color: const Color(0xFF0D9488),
                      ),
                      const SizedBox(width: 8),
                      _buildStatBox(
                        label: 'Izin',
                        value: '${_ringkasan['izin'] ?? 0}',
                        color: const Color(0xFFD97706),
                      ),
                      const SizedBox(width: 8),
                      _buildStatBox(
                        label: 'Sakit',
                        value: '${_ringkasan['sakit'] ?? 0}',
                        color: const Color(0xFFDC2626),
                      ),
                    ],
                  ),

                  const SizedBox(height: 14),

                  // 4. Daftar Riwayat Presensi PKL
                  if (_riwayatList.isEmpty)
                    Container(
                      padding: const EdgeInsets.all(24),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: const Color(0xFFE2E8F0)),
                      ),
                      child: const Center(
                        child: Text(
                          'Belum ada riwayat presensi PKL pada bulan ini.',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 12.5,
                            color: Color(0xFF64748B),
                          ),
                        ),
                      ),
                    )
                  else
                    ListView.separated(
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      itemCount: _riwayatList.length,
                      separatorBuilder: (_, __) => const SizedBox(height: 8),
                      itemBuilder: (context, index) {
                        final item = _riwayatList[index];
                        final String status =
                            (item['status'] ?? 'hadir').toString().toLowerCase();
                        final String tgl = (item['tanggal'] ?? '-').toString();
                        final bool isHadirItem = status == 'hadir';

                        return Container(
                          padding: const EdgeInsets.all(13),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(color: const Color(0xFFE2E8F0)),
                          ),
                          child: Row(
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      tgl,
                                      style: const TextStyle(
                                        fontSize: 13,
                                        fontWeight: FontWeight.w800,
                                        color: Color(0xFF0F172A),
                                      ),
                                    ),
                                    const SizedBox(height: 3),
                                    Text(
                                      isHadirItem
                                          ? 'Masuk: ${_formatJam(item['jam_masuk'])} WIB  •  Pulang: ${_formatJam(item['jam_pulang'])} WIB'
                                          : 'Keterangan: ${item['keterangan'] ?? status}',
                                      style: const TextStyle(
                                        fontSize: 11.5,
                                        color: Color(0xFF64748B),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 8),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 4,
                                ),
                                decoration: BoxDecoration(
                                  color: isHadirItem
                                      ? const Color(0xFFD1FAE5)
                                      : const Color(0xFFFEF3C7),
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: Text(
                                  status.toUpperCase(),
                                  style: TextStyle(
                                    fontSize: 10,
                                    fontWeight: FontWeight.w800,
                                    color: isHadirItem
                                        ? const Color(0xFF047857)
                                        : const Color(0xFFB45309),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        );
                      },
                    ),
                ],
              ),
            ),
    );
  }

  Widget _buildTimeBox({
    required String label,
    required String value,
    required bool active,
    required Color activeColor,
  }) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: active
            ? activeColor.withValues(alpha: 0.08)
            : const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: active
              ? activeColor.withValues(alpha: 0.35)
              : const Color(0xFFE2E8F0),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                label,
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  color: active ? activeColor : const Color(0xFF64748B),
                ),
              ),
              Icon(
                active ? Icons.check_circle_rounded : Icons.schedule_rounded,
                size: 14,
                color: active ? activeColor : const Color(0xFF94A3B8),
              ),
            ],
          ),
          const SizedBox(height: 5),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 13.5,
              fontWeight: FontWeight.w800,
              color: active ? const Color(0xFF0F172A) : const Color(0xFF94A3B8),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStatBox({
    required String label,
    required String value,
    required Color color,
  }) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 8),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: const Color(0xFFE2E8F0)),
        ),
        child: Column(
          children: [
            Text(
              label,
              style: const TextStyle(
                fontSize: 10.5,
                fontWeight: FontWeight.w700,
                color: Color(0xFF64748B),
              ),
            ),
            const SizedBox(height: 2),
            Text(
              value,
              style: TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w900,
                color: color,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
