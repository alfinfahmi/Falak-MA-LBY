import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';
import '../services/catatan_wafat_service.dart';
import '../services/kegiatan_service.dart';

/// Cadangan manual data pribadi (catatan wafat + catatan kegiatan) berupa
/// pesan teks yang bisa dikirim ke WhatsApp/Drive/email, lalu ditempel
/// kembali lewat "Pulihkan" (di HP yang sama setelah instal ulang, atau HP
/// lain).
Future<void> bagikanCadangan(BuildContext context) async {
  final wafat = await CatatanWafatService.instance.semua();
  final kegiatan = await KegiatanService.instance.semua();
  if (wafat.isEmpty && kegiatan.isEmpty) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Belum ada catatan yang disimpan')));
    }
    return;
  }
  final teks = 'Cadangan Falak MA-LBY: ${wafat.length} catatan wafat, ${kegiatan.length} catatan kegiatan.\n'
      'Untuk memulihkan: buka Hitungan Wafat atau Catatan Kegiatan > menu > Pulihkan, lalu tempel seluruh pesan ini.\n\n'
      '${CatatanWafatService.keTeksCadangan(wafat, kegiatan: kegiatan)}';
  await Share.share(teks, subject: 'Cadangan catatan Falak MA-LBY');
}

/// Mengembalikan true bila ada data yang dipulihkan.
Future<bool> pulihkanCadangan(BuildContext context) async {
  final ctrl = TextEditingController();
  final teks = await showDialog<String>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: const Text('Pulihkan catatan'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Text('Tempel pesan cadangan yang pernah dikirim (WhatsApp, email, catatan, dll).',
              style: TextStyle(fontSize: 13)),
          const SizedBox(height: 8),
          TextField(
            controller: ctrl,
            maxLines: 4,
            decoration: const InputDecoration(border: OutlineInputBorder(), hintText: 'FALAK-MALBY-WAFAT-v1 ...'),
          ),
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              icon: const Icon(Icons.content_paste, size: 18),
              label: const Text('Tempel dari clipboard'),
              onPressed: () async {
                final d = await Clipboard.getData(Clipboard.kTextPlain);
                if (d?.text != null) ctrl.text = d!.text!;
              },
            ),
          ),
        ],
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Batal')),
        TextButton(onPressed: () => Navigator.pop(ctx, ctrl.text), child: const Text('Pulihkan')),
      ],
    ),
  );
  ctrl.dispose();
  if (teks == null || teks.trim().isEmpty) return false;
  try {
    final n = await CatatanWafatService.instance.pulihkan(teks);
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('${n.wafat} catatan wafat dan ${n.kegiatan} kegiatan dipulihkan')));
    }
    return true;
  } catch (_) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('Teks cadangan tidak dikenali. Pastikan seluruh pesan cadangan ikut ditempel.')));
    }
    return false;
  }
}
