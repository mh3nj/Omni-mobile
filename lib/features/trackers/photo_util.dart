import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../../theme/app_colors.dart';

/// Picks an image from the gallery and returns a web-compatible data URL.
Future<String?> pickPhotoDataUrl() async {
  try {
    final x = await ImagePicker().pickImage(source: ImageSource.gallery, maxWidth: 1280, imageQuality: 70);
    if (x == null) return null;
    final bytes = await x.readAsBytes();
    final name = x.name.toLowerCase();
    final mime = name.endsWith('.png') ? 'png' : 'jpeg';
    return 'data:image/$mime;base64,${base64Encode(bytes)}';
  } catch (_) {
    return null;
  }
}

ImageProvider? photoProvider(String? raw) {
  if (raw == null || raw.isEmpty) return null;
  final data = raw.contains(',') ? raw.split(',').last : raw;
  try {
    return MemoryImage(base64Decode(data));
  } catch (_) {
    return null;
  }
}

class PhotoPickerBox extends StatelessWidget {
  final String label;
  final String? value;
  final VoidCallback onPick;
  final VoidCallback? onClear;
  const PhotoPickerBox({super.key, required this.label, required this.value, required this.onPick, this.onClear});

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final provider = photoProvider(value);
    return InkWell(
      onTap: onPick,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        height: 120,
        width: double.infinity,
        decoration: BoxDecoration(color: c.bgTertiary, borderRadius: BorderRadius.circular(12), border: Border.all(color: c.border)),
        clipBehavior: Clip.antiAlias,
        child: provider == null
            ? Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.add_a_photo_outlined, size: 20, color: c.textTertiary),
                  const SizedBox(height: 6),
                  Text(label, style: TextStyle(fontSize: 11.5, color: c.textSecondary)),
                ],
              )
            : Stack(
                fit: StackFit.expand,
                children: [
                  Image(image: provider, fit: BoxFit.cover),
                  if (onClear != null)
                    Positioned(
                      right: 4,
                      top: 4,
                      child: InkWell(
                        onTap: onClear,
                        child: Container(
                          padding: const EdgeInsets.all(3),
                          decoration: BoxDecoration(color: Colors.black54, borderRadius: BorderRadius.circular(10)),
                          child: const Icon(Icons.close, size: 13, color: Colors.white),
                        ),
                      ),
                    ),
                ],
              ),
      ),
    );
  }
}
