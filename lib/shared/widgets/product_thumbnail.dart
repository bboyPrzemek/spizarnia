import 'dart:convert';
import 'dart:typed_data';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

import '../../domain/models/product.dart';
import '../../domain/models/product_type.dart';

class ProductThumbnail extends StatelessWidget {
  ProductThumbnail({super.key, required Product product, this.size = 52})
      : imageBase64 = product.imageBase64,
        imageUrl = product.imageUrl,
        type = product.type;

  const ProductThumbnail.raw({
    super.key,
    this.imageBase64,
    this.imageUrl,
    required this.type,
    this.size = 52,
  });

  final String? imageBase64;
  final String? imageUrl;
  final ProductType type;
  final double size;

  static final _cache = <String, Uint8List>{};

  static Uint8List _decode(String b64) {
    if (_cache.length > 200) _cache.clear();
    return _cache.putIfAbsent(b64, () => base64Decode(b64));
  }

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(12),
      child: SizedBox(width: size, height: size, child: _content(context)),
    );
  }

  Widget _content(BuildContext context) {
    final b64 = imageBase64;
    final url = imageUrl;
    if (b64 != null && b64.isNotEmpty) {
      return Image.memory(
        _decode(b64),
        fit: BoxFit.cover,
        gaplessPlayback: true,
        errorBuilder: (_, __, ___) => _placeholder(context),
      );
    }
    if (url != null) {
      return CachedNetworkImage(
        imageUrl: url,
        fit: BoxFit.cover,
        placeholder: (_, __) => _placeholder(context),
        errorWidget: (_, __, ___) => _placeholder(context),
      );
    }
    return _placeholder(context);
  }

  Widget _placeholder(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      color: scheme.secondaryContainer,
      child: Icon(
        type == ProductType.food ? Icons.restaurant : Icons.cleaning_services,
        color: scheme.onSecondaryContainer,
        size: size * 0.5,
      ),
    );
  }
}
