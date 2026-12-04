// tool/layer_rules.dart
//
// Logic thuần (không đọc file) của tool/check_layers.dart, tách riêng để test được.
// Luật: xem CLAUDE.md › Architecture.

/// Một ngoại lệ được phép vi phạm luật phụ thuộc. Bắt buộc có [reason],
/// và phải còn được dùng, nếu không check_layers sẽ báo lỗi.
class AllowedImport {
  const AllowedImport({
    required this.from,
    required this.to,
    required this.reason,
  });

  /// Prefix path (tính từ lib/src/) của file đang import.
  final String from;

  /// Prefix path (tính từ lib/src/) của file bị import.
  final String to;

  final String reason;
}

class LayerViolation {
  const LayerViolation({
    required this.location,
    required this.message,
    required this.fix,
  });

  /// `lib/src/<file>:<dòng>`, hoặc `tool/layer_allowlist.dart` với lỗi allowlist.
  final String location;
  final String message;
  final String fix;

  @override
  String toString() => '$location\n  ✗ $message\n  → $fix';
}

const _allowlistFile = 'tool/layer_allowlist.dart';

/// Thứ tự tầng: chỉ được import tầng bằng hoặc thấp hơn.
/// `rust/` là binding sinh bởi flutter_rust_bridge, ngang hàng core.
int? _tierOf(String path) => switch (path.split('/').first) {
  'app' => 3,
  'features' => 2,
  'kits' => 1,
  'core' || 'rust' => 0,
  _ => null,
};

bool _isGenerated(String path) =>
    path.startsWith('rust/') ||
    path.endsWith('.g.dart') ||
    path.endsWith('.freezed.dart') ||
    path.endsWith('.config.dart');

/// Tên module cấp 2, vd `features/quote/...` → `quote`.
String _moduleOf(String path) => path.split('/')[1];

/// Kiểm tra mọi import nội bộ trong [sources] (key: path tính từ lib/src/, dùng `/`).
///
/// Trả về danh sách vi phạm, rỗng nghĩa là đạt. Ngoại lệ trong [allowlist] không
/// có lý do hoặc không còn khớp import nào cũng bị tính là vi phạm.
List<LayerViolation> checkLayers({
  required String packageName,
  required Map<String, String> sources,
  required List<AllowedImport> allowlist,
}) {
  final importPattern = RegExp(
    "^\\s*(?:import|export)\\s+'package:${RegExp.escape(packageName)}/src/([^']+)'",
  );
  final violations = <LayerViolation>[];
  final usedAllowlist = <AllowedImport>{};

  for (final entry in sources.entries) {
    final from = entry.key;
    if (_isGenerated(from)) continue;

    final fromTier = _tierOf(from);
    if (fromTier == null) {
      violations.add(
        LayerViolation(
          location: 'lib/src/$from',
          message: 'file nằm ngoài 4 tầng app/ features/ kits/ core/',
          fix: 'chuyển file vào đúng tầng; không tạo ngăn chung kiểu shared/',
        ),
      );
      continue;
    }

    final lines = entry.value.split('\n');
    for (var i = 0; i < lines.length; i++) {
      final match = importPattern.firstMatch(lines[i]);
      if (match == null) continue;
      final to = match.group(1)!;

      final problem = _problemOf(from, fromTier, to);
      if (problem == null) continue;

      final allowed = allowlist.where(
        (a) => from.startsWith(a.from) && to.startsWith(a.to),
      );
      if (allowed.isNotEmpty) {
        usedAllowlist.addAll(allowed);
        continue;
      }

      violations.add(
        LayerViolation(
          location: 'lib/src/$from:${i + 1}',
          message: '${problem.$1} (import $to)',
          fix: problem.$2,
        ),
      );
    }
  }

  for (final a in allowlist) {
    if (a.reason.trim().isEmpty) {
      violations.add(
        LayerViolation(
          location: _allowlistFile,
          message: 'ngoại lệ ${a.from} → ${a.to} thiếu lý do',
          fix: 'ghi rõ lý do vào `reason`, hoặc sửa code rồi xoá ngoại lệ',
        ),
      );
    } else if (!usedAllowlist.contains(a)) {
      violations.add(
        LayerViolation(
          location: _allowlistFile,
          message: 'ngoại lệ ${a.from} → ${a.to} không còn dùng',
          fix: 'xoá ngoại lệ này khỏi allowlist',
        ),
      );
    }
  }

  return violations;
}

/// Trả về (mô tả vi phạm, cách sửa), hoặc null nếu import hợp lệ.
(String, String)? _problemOf(String from, int fromTier, String to) {
  final toTier = _tierOf(to);
  // File đích nằm ngoài các tầng: chính file đó sẽ bị báo riêng.
  if (toTier == null) return null;

  if (toTier > fromTier) {
    return (
      '${from.split('/').first}/ không được import tầng cao hơn ${to.split('/').first}/',
      'chuyển phần dùng chung xuống core/, hoặc để tầng trên truyền vào '
          '(constructor, builder, DI) thay vì import ngược',
    );
  }

  final fromRoot = from.split('/').first;
  final toRoot = to.split('/').first;

  if (fromRoot == 'kits' &&
      toRoot == 'kits' &&
      _moduleOf(from) != _moduleOf(to)) {
    return (
      'kit không được import kit khác',
      'mỗi kit phải port được riêng; đưa phần chung xuống core/',
    );
  }

  if (fromRoot == 'features' && toRoot == 'features') {
    if (_moduleOf(from) != _moduleOf(to)) {
      return (
        'feature không được import feature khác',
        'ghép ở app/router, hoặc chuyển phần chung xuống core/; feature dashboard '
            'thì thêm ngoại lệ có lý do vào $_allowlistFile',
      );
    }
    final inPresentation = from.split('/').contains('presentation');
    if (inPresentation &&
        (to.contains('/data/datasources/') ||
            to.endsWith('_repository_impl.dart'))) {
      return (
        'presentation không được import datasource hay repository impl',
        'cubit nhận repository interface (repository/<f>_repository.dart) qua constructor',
      );
    }
  }

  return null;
}
