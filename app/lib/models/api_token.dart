import '../l10n/l10n.dart';

/// What a personal access token lets an AI client do. The wire values are
/// shared with the backend (`models.rs`, `TokenScope`).
/// Each scope adds to the one before it.
enum TokenScope {
  read('read'),
  write('write'),
  manage('manage');

  final String wire;
  String get label => switch (this) {
    TokenScope.read => L10n.current.tokenScopeRead,
    TokenScope.write => L10n.current.tokenScopeWrite,
    TokenScope.manage => L10n.current.tokenScopeManage,
  };

  const TokenScope(this.wire);

  /// An unknown scope reads as the narrowest.
  static TokenScope fromWire(String? value) => TokenScope.values.firstWhere(
    (scope) => scope.wire == value,
    orElse: () => read,
  );
}

/// What a token may do, and the workspaces it reaches (null for all of them).
typedef TokenAccess = ({TokenScope scope, List<String>? workspaceIds});

/// A token as its owner sees it listed. The secret is never part of it.
class ApiToken {
  final String id;
  final String name;
  final TokenScope scope;
  final DateTime createdAt;
  final DateTime? lastUsedAt;

  /// The workspaces the token reaches; null for every workspace.
  final List<String>? workspaceIds;

  const ApiToken({
    required this.id,
    required this.name,
    required this.scope,
    required this.createdAt,
    this.lastUsedAt,
    this.workspaceIds,
  });

  factory ApiToken.fromJson(Map<String, dynamic> json) => ApiToken(
    id: json['id'] as String,
    name: json['name'] as String? ?? '',
    scope: TokenScope.fromWire(json['scope'] as String?),
    createdAt:
        DateTime.tryParse(json['created_at'] as String? ?? '') ??
        DateTime.now(),
    lastUsedAt: DateTime.tryParse(json['last_used_at'] as String? ?? ''),
    workspaceIds: switch (json) {
      {'workspace_ids': final List ids} => ids.cast<String>(),
      // A server from before a token could reach several names just the one.
      {'workspace_id': final String id} => [id],
      _ => null,
    },
  );
}

/// A token just created: the one time its secret is shown.
class CreatedApiToken {
  final ApiToken token;
  final String secret;

  const CreatedApiToken({required this.token, required this.secret});

  factory CreatedApiToken.fromJson(Map<String, dynamic> json) =>
      CreatedApiToken(
        token: ApiToken.fromJson(json),
        secret: json['secret'] as String,
      );
}

/// Where an MCP client connects.
String mcpUrl(String baseUrl) =>
    '${baseUrl.replaceAll(RegExp(r'/+$'), '')}/api/mcp';

/// The command that adds this server to Claude Code.
String claudeCodeCommand(String baseUrl, String secret) =>
    'claude mcp add --transport http skippy ${mcpUrl(baseUrl)} '
    '--header "Authorization: Bearer $secret"';
