import 'dart:io';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:http/http.dart' as http;
import 'package:siawi_app/app/data/api_service.dart';
import 'package:siawi_app/utils/colors.dart';

class UploadFoto extends StatefulWidget {
  final VoidCallback signOut;
  const UploadFoto(this.signOut, {super.key});

  @override
  State<UploadFoto> createState() => _UploadFotoState();
}

class _UploadFotoState extends State<UploadFoto> {
  var appBarHeight = AppBar().preferredSize.height;
  File? _image;
  final picker = ImagePicker();

  Future<String?> getIdSiswa() async {
    SharedPreferences preferences = await SharedPreferences.getInstance();
    String? idSiswa = preferences.getString('idSiswa');
    return idSiswa;
  }

  @override
  void initState() {
    super.initState();
    getIdSiswa().then((idSiswa) {
      if (idSiswa != null) {
        _lihatData(idSiswa);
      }
    });
  }

  bool loading = false;
  String? namaSiswa;
  String? namaJurusan;
  String? namaKelas;
  String? fileFoto;

  Future<void> _lihatData(String idSiswa) async {
    if (mounted) {
      setState(() {
        loading = true;
      });
    }
    try {
      final datasiswa = await ApiService.get('/home/$idSiswa', forceRefresh: true);
      if (datasiswa != null && datasiswa['data'] != null) {
        var siswaData = datasiswa['data'];
        var kelasData = siswaData['kelas'];
        var jurusanData = siswaData['jurusan'];
        if (siswaData['nis'] != null && mounted) {
          setState(() {
            namaSiswa = siswaData['nama_siswa']?.toString().toUpperCase();
            namaKelas = kelasData != null ? kelasData['nama_kelas']?.toString() : null;
            namaJurusan = jurusanData != null ? jurusanData['nama_jurusan']?.toString() : null;
            fileFoto = siswaData['foto']?.toString();
          });
        }
      }
    } catch (e) {
      debugPrint('Error fetching data: $e');
    }
    if (mounted) {
      setState(() {
        loading = false;
      });
    }
  }

  Future<void> _pickImage() async {
    try {
      final pickedFile = await picker.pickImage(source: ImageSource.gallery);
      if (!mounted) return;
      setState(() {
        if (pickedFile != null) {
          _image = File(pickedFile.path);
        }
      });
    } catch (e) {
      debugPrint('Error picking image: $e');
    }
  }

  Future<bool> _uploadImage(String idSiswa) async {
    if (mounted) {
      setState(() {
        loading = true;
      });
    }

    bool isSuccess = false;
    try {
      var request = http.MultipartRequest(
        'POST',
        Uri.parse('${ApiService.baseUrl}/uploadFoto/$idSiswa'),
      );
      request.files.add(
        await http.MultipartFile.fromPath('foto', _image!.path),
      );

      var response = await request.send().timeout(const Duration(seconds: 25));

      if (response.statusCode >= 200 && response.statusCode < 300) {
        isSuccess = true;
        ApiService.clearCache();
        await _lihatData(idSiswa); // Refresh data
      } else {
        debugPrint('Image upload failed with status: ${response.statusCode}');
      }
    } catch (e) {
      debugPrint('Error uploading image: $e');
    }

    if (mounted) {
      setState(() {
        loading = false;
      });
    }
    return isSuccess;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        backgroundColor: AppColors.mainColor,
        centerTitle: true,
        leading: BackButton(color: AppColors.white),
        title: Text(
          'SI AWI',
          style: TextStyle(color: AppColors.white),
        ),
        actions: [
          Padding(
            padding: EdgeInsets.fromLTRB(0, 0, 15, 0),
            child: Image.asset(
              'assets/logo/logo-splash.png',
              width: 30,
            ),
          )
        ],
      ),
      backgroundColor: Colors.grey[200],
      body: loading
          ? const Center(child: CircularProgressIndicator())
          : SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
              child: SafeArea(
                child: Center(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      Container(
                        padding: const EdgeInsets.only(top: 20),
                        child: ClipOval(
                          child: _image == null
                              ? (fileFoto != null &&
                                      fileFoto!.isNotEmpty &&
                                      fileFoto != 'null'
                                  ? Transform.scale(
                                      scale: 1.16,
                                      alignment: Alignment.center,
                                      child: Image.network(
                                        'https://siawi.smkwisataindonesia.sch.id/storage/foto-siswa/$fileFoto',
                                        width: 150,
                                        height: 150,
                                        fit: BoxFit.cover,
                                        alignment: const Alignment(0, -0.75),
                                        errorBuilder: (_, __, ___) =>
                                            Image.asset(
                                          'assets/images/avatar_male.png',
                                          width: 150,
                                          height: 150,
                                          fit: BoxFit.cover,
                                        ),
                                      ),
                                    )
                                  : Image.asset(
                                      'assets/images/avatar_male.png',
                                      width: 150,
                                      height: 150,
                                      fit: BoxFit.cover,
                                    ))
                              : Image.file(
                                  _image!,
                                  width: 150,
                                  height: 150,
                                  fit: BoxFit.cover,
                                  alignment: Alignment.topCenter,
                                ),
                        ),
                      ),
                      const SizedBox(height: 12),
                      _buildTitle('Upload Foto'),
                      const SizedBox(height: 16),
                      ElevatedButton(
                        onPressed: _pickImage,
                        child: const Text('Pilih Foto'),
                      ),
                      const SizedBox(height: 12),
                      ElevatedButton(
                        onPressed: () async {
                          final messenger = ScaffoldMessenger.of(context);
                          String? idSiswa = await getIdSiswa();
                          if (idSiswa != null && _image != null) {
                            final success = await _uploadImage(idSiswa);
                            if (success) {
                              messenger.showSnackBar(
                                const SnackBar(
                                  content: Text('Foto Berhasil Diubah'),
                                  backgroundColor: Colors.green,
                                ),
                              );
                            } else {
                              messenger.showSnackBar(
                                const SnackBar(
                                  content: Text('Gagal mengunggah foto. Periksa koneksi Anda.'),
                                  backgroundColor: Colors.red,
                                ),
                              );
                            }
                          } else {
                            messenger.showSnackBar(
                              const SnackBar(
                                content: Text('Pilih Foto Terlebih Dahulu'),
                                backgroundColor: Colors.red,
                              ),
                            );
                          }
                        },
                        child: const Text('Simpan Foto'),
                      ),
                    ],
                  ),
                ),
              ),
            ),
    );
  }
}

Widget _buildTitle(String text) {
  return Container(
    padding: const EdgeInsets.only(top: 10),
    child: Text(
      text,
      maxLines: 2,
      style: const TextStyle(
        fontWeight: FontWeight.bold,
        fontSize: 16,
        color: Colors.black,
      ),
    ),
  );
}
