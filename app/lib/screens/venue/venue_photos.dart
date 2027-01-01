import 'dart:typed_data';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import '../../l10n/tr.dart';
import '../../services/supabase_service.dart';
import '../../theme/yalla_theme.dart';
import '../../widgets/yalla_widgets.dart';

/// A photo from the library as PNG, or null when nothing was chosen.
Future<Uint8List?> pickPicture() async {
  final file = await ImagePicker().pickImage(
      source: ImageSource.gallery,
      maxWidth: 1600,
      maxHeight: 1600,
      imageQuality: 85,
      requestFullMetadata: false);
  if (file == null) return null;
  if (await file.length() > 10 * 1024 * 1024) throw const FormatException();
  final bytes = await file.readAsBytes();
  // Decode and re-encode so uploaded files contain pixels only, without EXIF location.
  final codec = await ui.instantiateImageCodecWithSize(
      await ui.ImmutableBuffer.fromUint8List(bytes),
      getTargetSize: (w, h) => w >= h
          ? ui.TargetImageSize(width: w.clamp(1, 1600))
          : ui.TargetImageSize(height: h.clamp(1, 1600)));
  final ui.FrameInfo frame;
  try {
    frame = await codec.getNextFrame();
  } finally {
    codec.dispose();
  }
  final ByteData? png;
  try {
    png = await frame.image.toByteData(format: ui.ImageByteFormat.png);
  } finally {
    frame.image.dispose();
  }
  return png?.buffer.asUint8List();
}

class VenuePhotos extends StatefulWidget {
  const VenuePhotos(
      {super.key,
      required this.photos,
      required this.onChanged,
      required this.busy});
  final List<VenuePhoto> photos;
  final ValueChanged<List<VenuePhoto>> onChanged;
  final bool busy;

  @override
  State<VenuePhotos> createState() => _VenuePhotosState();
}

class _VenuePhotosState extends State<VenuePhotos> {
  bool picking = false;
  String? error;
  Future<void> pick() async {
    setState(() {
      picking = true;
      error = null;
    });
    try {
      final png = await pickPicture();
      if (!mounted || png == null) return;
      widget.onChanged(
          [...widget.photos, VenuePhoto.added(png)]);
    } catch (_) {
      if (mounted)
        setState(() => error = isEn
            ? 'Choose a valid photo under 10 MB.'
            : 'اختار صورة صالحة أقل من ١٠ ميگابايت.');
    } finally {
      if (mounted) setState(() => picking = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final photos = widget.photos;
    final locked = widget.busy || picking;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Row(children: [
        Expanded(
            child: Text(isEn ? 'Venue photos' : 'صور المكان',
                style: Txt.headline)),
        TextButton.icon(
            onPressed: locked || photos.length >= 10 ? null : pick,
            icon: picking
                ? const SizedBox.square(
                    dimension: 18,
                    child: CircularProgressIndicator(strokeWidth: 2))
                : const Icon(Icons.add_photo_alternate_outlined),
            label: Text(isEn ? 'Add photo' : 'أضف صورة')),
      ]),
      if (photos.isNotEmpty)
        SizedBox(
            height: 140,
            child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: photos.length,
                separatorBuilder: (_, __) => const SizedBox(width: 10),
                itemBuilder: (_, i) {
                  final p = photos[i];
                  return SizedBox(
                      width: 155,
                      child: ClipRRect(
                          borderRadius: BorderRadius.circular(18),
                          child: Stack(fit: StackFit.expand, children: [
                            if (p.bytes != null)
                              Image.memory(p.bytes!,
                                  fit: BoxFit.cover, cacheWidth: 400)
                            else
                              PlaceImage(url: p.url),
                            PositionedDirectional(
                                top: 3,
                                end: 3,
                                child: IconButton.filled(
                                    style: IconButton.styleFrom(
                                        backgroundColor: Colors.black54,
                                        foregroundColor: Colors.white),
                                    tooltip:
                                        isEn ? 'Remove photo' : 'إزالة الصورة',
                                    onPressed: locked
                                        ? null
                                        : () => widget.onChanged(
                                            [...photos]..removeAt(i)),
                                    icon: const Icon(Icons.close, size: 19))),
                            PositionedDirectional(
                                bottom: 6,
                                start: 8,
                                end: 8,
                                child: TextButton(
                                    style: TextButton.styleFrom(
                                        backgroundColor: i == 0
                                            ? AppColors.accent
                                            : Colors.black87,
                                        foregroundColor: Colors.white,
                                        disabledForegroundColor: Colors.white),
                                    onPressed: locked || i == 0
                                        ? null
                                        : () => widget.onChanged([...photos]
                                          ..removeAt(i)
                                          ..insert(0, p)),
                                    child: Text(i == 0
                                        ? (isEn ? 'Cover' : 'الغلاف')
                                        : (isEn
                                            ? 'Set as cover'
                                            : 'خلّيها الغلاف')))),
                          ])));
                })),
      if (error != null)
        Text(error!, style: TextStyle(color: AppColors.danger)),
      const SizedBox(height: 6),
      Text(
          isEn
              ? 'Up to 10 photos. Save to update the public gallery.'
              : 'لحد ١٠ صور. اضغط احفظ حتى تتحدّث الصور والغلاف.',
          style: Txt.footnote),
      const Divider(height: 26),
    ]);
  }
}
