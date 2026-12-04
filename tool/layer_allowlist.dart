// tool/layer_allowlist.dart
//
// Ngoại lệ có chủ đích của luật phụ thuộc (CLAUDE.md › Architecture).
// Mỗi ngoại lệ bắt buộc có lý do; ngoại lệ không còn khớp import nào sẽ bị check_layers báo.

import 'layer_rules.dart';

const layerAllowlist = <AllowedImport>[
  AllowedImport(
    from: 'features/home/',
    to: 'features/quote/presentation/',
    reason: 'home là dashboard ghép widget/cubit của các feature khác',
  ),
  AllowedImport(
    from: 'features/home/',
    to: 'features/auth/data/models/',
    reason: 'HomePage nhận LoginResponse của user đã đăng nhập từ router',
  ),
  AllowedImport(
    from: 'core/storage/',
    to: 'features/auth/data/models/',
    reason:
        'nợ kỹ thuật: SecureStorageService lưu nguyên LoginResponse; '
        'sẽ đổi sang primitive (xem .agent_chien/GOAL.md)',
  ),
];
