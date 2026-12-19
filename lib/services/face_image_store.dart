import 'dart:io';
import 'dart:typed_data';

import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';

/// 的の顔画像の選択・保存・読み込み。
///
/// 画像はアプリのドキュメントディレクトリにだけ保存する(通信は一切しない)。
/// 次回起動時も同じファイルを読み込むので、画像が保持される。
class FaceImageStore {
  const FaceImageStore._();

  static const String _fileName = 'target_face.img';

  static Future<File> _file() async {
    final dir = await getApplicationDocumentsDirectory();
    return File('${dir.path}/$_fileName');
  }

  /// 保存済みの画像を読む。無ければ(または読めなければ)null
  static Future<Uint8List?> load() async {
    try {
      final f = await _file();
      if (!await f.exists()) return null;
      return await f.readAsBytes();
    } catch (_) {
      return null;
    }
  }

  /// ギャラリーから画像を選んで保存する。キャンセルされたら null
  static Future<Uint8List?> pickAndSave() async {
    final picked = await ImagePicker().pickImage(
      source: ImageSource.gallery,
      // 顔に使うだけなので縮小して保存(メモリと容量の節約)
      maxWidth: 600,
      maxHeight: 600,
      imageQuality: 90,
    );
    if (picked == null) return null;
    final bytes = await picked.readAsBytes();
    final f = await _file();
    await f.writeAsBytes(bytes, flush: true);
    return bytes;
  }

  /// 保存済みの画像を消す(デフォルトの顔に戻す)
  static Future<void> delete() async {
    try {
      final f = await _file();
      if (await f.exists()) await f.delete();
    } catch (_) {
      // 消せなくても致命的ではないので無視
    }
  }
}
