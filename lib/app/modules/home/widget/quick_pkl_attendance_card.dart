import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:siawi_app/app/data/api_service.dart';
import 'package:siawi_app/app/data/pkl_service.dart';
import 'package:siawi_app/app/modules/pengajuan_pkl/views/pkl_main_view.dart';
import 'package:siawi_app/utils/colors.dart';

class QuickPklAttendanceCard extends StatefulWidget {
  final VoidCallback signOut;

  const QuickPklAttendanceCard(this.signOut, {super.key});

  @override
  State<QuickPklAttendanceCard> createState() => _QuickPklAttendanceCardState();
}

class _QuickPklAttendanceCardState extends State<QuickPklAttendanceCard> {
  bool isPklActive = false;
  String namaPerusahaan = '-';
  String actionType = 'masuk'; // 'masuk' | 'pulang' | 'selesai'
  String actionLabel = 'Presensi Masuk';
  String? jamMasuk;
  String? jamPulang;

  @override
  void initState() {
    super.initState();
    _loadPklData();
  }

  Future<void> _loadPklData() async {
    try {
      SharedPreferences prefs = await SharedPreferences.getInstance();
      String? idSiswa = prefs.getString('idSiswa');
      if (idSiswa == null) return;

      // Cek cache dulu
      String? cacheRaw = prefs.getString('cached_student_header_$idSiswa');
      if (cacheRaw != null && cacheRaw.isNotEmpty) {
        try {
          var cMap = jsonDecode(cacheRaw);
          bool cachedActive = cMap['isPklActive'] != null
              ? cMap['isPklActive'] == true
              : (cMap['hasPkl'] == true &&
                  cMap['pklNamaPerusahaan'] != null &&
                  cMap['pklNamaPerusahaan'] != '-' &&
                  !['selesai', 'ditolak', 'batal', 'belum ditempatkan']
                      .contains((cMap['pklRawStatus'] ?? cMap['pklStatus'] ?? '').toString().toLowerCase()));
          if (mounted) {
            setState(() {
              isPklActive = cachedActive;
              if (cMap['pklNamaPerusahaan'] != null) {
                namaPerusahaan = cMap['pklNamaPerusahaan'];
              }
            });
          }
        } catch (_) {}
      }

      // Ambil data fresh dari API /home/$idSiswa
      final res = await ApiService.get('/home/$idSiswa', silent: true);
      if (res != null && mounted) {
        final pData = res['siswaPkl'];
        final quickAction = res['quickPklAction'];

        if (pData != null && pData['perusahaan'] != null) {
          final per = pData['perusahaan'];
          bool aktif = PklService.isPklWithinPeriod(
            Map<String, dynamic>.from(pData),
          );

          setState(() {
            isPklActive = aktif;
            namaPerusahaan = per['nama_perusahaan'] ?? namaPerusahaan;
            if (quickAction != null) {
              actionType = quickAction['action_type'] ?? 'masuk';
              actionLabel = quickAction['action_label'] ?? 'Presensi Masuk';
              jamMasuk = quickAction['jam_masuk'];
              jamPulang = quickAction['jam_pulang'];
            }
          });
        } else {
          setState(() {
            isPklActive = false;
          });
        }
      }
    } catch (_) {}
  }

  void _navigateToPklView() {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => PklMainView(widget.signOut, initialTabIndex: 0),
      ),
    ).then((_) => _loadPklData());
  }

  String _formatJam(String? rawJam) {
    if (rawJam == null) return '--:--';
    final s = rawJam.trim();
    if (s.isEmpty || s == '-') return '--:--';
    return s.length >= 5 ? s.substring(0, 5) : s;
  }

  @override
  Widget build(BuildContext context) {
    if (!isPklActive) {
      return const SizedBox.shrink();
    }

    String subText = 'Hari ini belum presensi';
    String timeText = 'Shift Fleksibel';
    Color btnBg = Colors.white;
    Color btnText = AppColors.mainColor;

    if (actionType == 'pulang') {
      subText = 'Masuk: ${_formatJam(jamMasuk)} WIB';
      timeText = 'Sedang Bertugas';
      btnBg = Colors.teal.shade400;
      btnText = Colors.blueGrey.shade900;
    } else if (actionType == 'selesai') {
      subText = 'Masuk: ${_formatJam(jamMasuk)} • Pulang: ${_formatJam(jamPulang)}';
      timeText = '✓ Selesai';
      btnBg = Colors.white.withValues(alpha: 0.2);
      btnText = Colors.white;
    }

    return Container(
      margin: const EdgeInsets.fromLTRB(15, 0, 15, 16),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            AppColors.mainColor,
            AppColors.sixColor,
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: AppColors.mainColor.withValues(alpha: 0.35),
            blurRadius: 12,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: _navigateToPklView,
          borderRadius: BorderRadius.circular(20),
          child: Padding(
            padding: const EdgeInsets.all(16.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text(
                      'PRESENSI KERJA INDUSTRI (PKL)',
                      style: TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.bold,
                        letterSpacing: 0.8,
                        color: Color(0xFFDDD4FF),
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.2),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: const Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.business_center, size: 12, color: Colors.white),
                          SizedBox(width: 4),
                          Text('Aktif', style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: Colors.white)),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  namaPerusahaan,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    color: Colors.white,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 4),
                Row(
                  children: [
                    Icon(Icons.location_on, size: 14, color: Colors.teal.shade300),
                    const SizedBox(width: 4),
                    const Text(
                      'Validasi Geofencing Radius Kantor',
                      style: TextStyle(fontSize: 11, color: Colors.white70, fontWeight: FontWeight.w500),
                    ),
                  ],
                ),
                const Divider(color: Colors.white24, height: 22),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            subText,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontSize: 10, color: Color(0xFFDDD4FF)),
                          ),
                          const SizedBox(height: 1),
                          Text(
                            timeText,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Colors.white),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: btnBg,
                        foregroundColor: btnText,
                        elevation: 2,
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      ),
                      onPressed: _navigateToPklView,
                      icon: Icon(
                        actionType == 'selesai' ? Icons.check_circle : (actionType == 'pulang' ? Icons.logout : Icons.login),
                        size: 16,
                      ),
                      label: Text(
                        actionLabel,
                        style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

