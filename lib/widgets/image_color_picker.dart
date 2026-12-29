import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:lucide_icons/lucide_icons.dart';

import '../l10n/l10n_helper.dart';
import '../services/api_service.dart';
import 'server_image.dart';

/// Fotoğraftan renk seçme (eyedropper) widget'ı.
/// Kullanıcı fotoğrafa dokunarak piksel rengini seçer.
class ImageColorPicker extends StatefulWidget {
  final String imagePath;

  const ImageColorPicker({super.key, required this.imagePath});

  @override
  State<ImageColorPicker> createState() => _ImageColorPickerState();
}

class _ImageColorPickerState extends State<ImageColorPicker> {
  ui.Image? _image;
  ByteData? _byteData;
  Color _pickedColor = Colors.transparent;
  Offset? _tapPosition;
  final GlobalKey _imageKey = GlobalKey();

  @override
  void initState() {
    super.initState();
    _loadImage();
  }

  Future<void> _loadImage() async {
    final response = await http.get(
      Uri.parse(ApiService.getImageUrl(widget.imagePath)),
    );
    final bytes = response.bodyBytes;
    final codec = await ui.instantiateImageCodec(bytes);
    final frame = await codec.getNextFrame();
    final image = frame.image;
    final byteData = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
    setState(() {
      _image = image;
      _byteData = byteData;
    });
  }

  Color _getPixelColor(Offset localPosition, Size widgetSize) {
    if (_image == null || _byteData == null) return Colors.transparent;

    final imageWidth = _image!.width;
    final imageHeight = _image!.height;

    // Widget koordinatlarını görüntü koordinatlarına dönüştür (BoxFit.contain)
    final widgetAspect = widgetSize.width / widgetSize.height;
    final imageAspect = imageWidth / imageHeight;

    double renderWidth, renderHeight, offsetX, offsetY;

    if (widgetAspect > imageAspect) {
      // Yüksekliğe sığdır
      renderHeight = widgetSize.height;
      renderWidth = renderHeight * imageAspect;
      offsetX = (widgetSize.width - renderWidth) / 2;
      offsetY = 0;
    } else {
      // Genişliğe sığdır
      renderWidth = widgetSize.width;
      renderHeight = renderWidth / imageAspect;
      offsetX = 0;
      offsetY = (widgetSize.height - renderHeight) / 2;
    }

    final imgX = ((localPosition.dx - offsetX) / renderWidth * imageWidth)
        .round();
    final imgY = ((localPosition.dy - offsetY) / renderHeight * imageHeight)
        .round();

    if (imgX < 0 || imgX >= imageWidth || imgY < 0 || imgY >= imageHeight) {
      return Colors.transparent;
    }

    final pixelIndex = (imgY * imageWidth + imgX) * 4;
    if (pixelIndex + 3 >= _byteData!.lengthInBytes) return Colors.transparent;

    final r = _byteData!.getUint8(pixelIndex);
    final g = _byteData!.getUint8(pixelIndex + 1);
    final b = _byteData!.getUint8(pixelIndex + 2);
    final a = _byteData!.getUint8(pixelIndex + 3);

    return Color.fromARGB(a, r, g, b);
  }

  void _onPanUpdate(DragUpdateDetails details) {
    final renderBox =
        _imageKey.currentContext?.findRenderObject() as RenderBox?;
    if (renderBox == null) return;

    final localPos = renderBox.globalToLocal(details.globalPosition);
    final size = renderBox.size;
    final color = _getPixelColor(localPos, size);

    setState(() {
      _tapPosition = details.globalPosition;
      _pickedColor = color;
    });
  }

  void _onTapDown(TapDownDetails details) {
    final renderBox =
        _imageKey.currentContext?.findRenderObject() as RenderBox?;
    if (renderBox == null) return;

    final localPos = renderBox.globalToLocal(details.globalPosition);
    final size = renderBox.size;
    final color = _getPixelColor(localPos, size);

    setState(() {
      _tapPosition = details.globalPosition;
      _pickedColor = color;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(context.l10n.colorPickerTitle),
        actions: [
          if (_pickedColor != Colors.transparent)
            FilledButton.icon(
              onPressed: () => Navigator.pop(context, _pickedColor),
              icon: const Icon(LucideIcons.check, size: 18),
              label: Text(context.l10n.commonSelect),
            ),
          const SizedBox(width: 8),
        ],
      ),
      body: _image == null
          ? const Center(child: CircularProgressIndicator())
          : Stack(
              children: [
                // Fotoğraf
                Positioned.fill(
                  child: GestureDetector(
                    onTapDown: _onTapDown,
                    onPanUpdate: _onPanUpdate,
                    child: ServerImage(
                      imagePath: widget.imagePath,
                      key: _imageKey,
                      fit: BoxFit.contain,
                    ),
                  ),
                ),

                // Büyüteç ve renk göstergesi
                if (_tapPosition != null)
                  Positioned(
                    left: _tapPosition!.dx - 40,
                    top: _tapPosition!.dy - 100,
                    child: Column(
                      children: [
                        Container(
                          width: 80,
                          height: 80,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: _pickedColor,
                            border: Border.all(color: Colors.white, width: 3),
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black.withValues(alpha: 0.3),
                                blurRadius: 8,
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),

                // Alt bilgi çubuğu
                Positioned(
                  bottom: 0,
                  left: 0,
                  right: 0,
                  child: Container(
                    color: Colors.black87,
                    padding: const EdgeInsets.all(16),
                    child: Row(
                      children: [
                        Container(
                          width: 40,
                          height: 40,
                          decoration: BoxDecoration(
                            color: _pickedColor,
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(color: Colors.white, width: 2),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Text(
                          _pickedColor == Colors.transparent
                              ? context.l10n.colorPickerHint
                              : '#${_pickedColor.toARGB32().toRadixString(16).padLeft(8, '0').substring(2).toUpperCase()}',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 16,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
    );
  }
}
