import 'dart:io';
import 'live_camera.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

Future<String> savePhoto(XFile photo) async => photo.path;
Future<XFile?> loadPhoto(String key) async =>
    await File(key).exists() ? XFile(key) : null;
Future<void> prunePhotos(Set<String> keep) async {}
Widget preview(XFile photo) =>
    Image.file(File(photo.path), fit: BoxFit.contain);
Widget thumbnail(String key) => Image.file(File(key),
    width: 56,
    height: 56,
    fit: BoxFit.cover,
    errorBuilder: (_, __, ___) => const Icon(Icons.eco));

Future<XFile?> takePhoto(BuildContext context, ImagePicker picker,
        {String? liveCrop}) =>
    liveCrop != null && Platform.isAndroid
        ? Navigator.of(context).push<XFile>(
            MaterialPageRoute(builder: (_) => LiveCamera(liveCrop)))
        : picker.pickImage(
            source: ImageSource.camera, imageQuality: 85, maxWidth: 1600);
