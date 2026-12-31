import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'package:flutter/foundation.dart';
import '../models/workout_models.dart';
import '../state/workout_state.dart';

class GeminiModelOption {
  final String id;
  final String label;
  final String subtitle;

  const GeminiModelOption({
    required this.id,
    required this.label,
    required this.subtitle,
  });
}

enum AiWorkoutActionType {
  addDay,
  renameDay,
  deleteDay,
  setSchedule,
  addWorkout,
  updateWorkout,
  deleteWorkout,
  addDivider,
}

class AiWorkoutAction {
  final AiWorkoutActionType type;
  final String? dayId;
  final String? dayName;
  final String? newName;
  final String? workoutId;
  final String? workoutName;
  final int? sets;
  final int? reps;
  final String? rpe;
  final List<int> scheduledDays;
  final List<WorkoutItem> initialWorkouts;

  const AiWorkoutAction({
    required this.type,
    this.dayId,
    this.dayName,
    this.newName,
    this.workoutId,
    this.workoutName,
    this.sets,
    this.reps,
    this.rpe,
    this.scheduledDays = const [],
    this.initialWorkouts = const [],
  });

  bool get isDestructive =>
      type == AiWorkoutActionType.deleteDay ||
      type == AiWorkoutActionType.deleteWorkout;

  static const List<String> _weekdays = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];

  static String _formatDays(List<int> days) => days
      .where((d) => d >= 1 && d <= 7)
      .map((d) => _weekdays[d - 1])
      .join(', ');

  String get title {
    switch (type) {
      case AiWorkoutActionType.addDay:
        final label = (newName ?? dayName ?? 'New Workout').trim();
        final sched = _formatDays(scheduledDays);
        return sched.isNotEmpty ? 'Add day "$label" ($sched)' : 'Add day "$label"';
      case AiWorkoutActionType.renameDay:
        return 'Rename "${dayName ?? dayId ?? 'day'}" → "${newName ?? ''}"';
      case AiWorkoutActionType.deleteDay:
        return 'Delete day "${dayName ?? dayId ?? 'day'}"';
      case AiWorkoutActionType.setSchedule:
        final sched = _formatDays(scheduledDays);
        return sched.isNotEmpty
            ? 'Schedule "${dayName ?? dayId ?? 'day'}" on $sched'
            : 'Clear schedule for "${dayName ?? dayId ?? 'day'}"';
      case AiWorkoutActionType.addWorkout:
        final target = dayName ?? dayId ?? 'day';
        final rpeSuffix = (rpe != null && rpe!.isNotEmpty) ? ' • RPE $rpe' : '';
        return 'Add "${workoutName ?? 'Exercise'}" (${sets ?? 3} × ${reps ?? 10}$rpeSuffix) to $target';
      case AiWorkoutActionType.updateWorkout:
        final target = dayName ?? dayId ?? 'day';
        final orig = workoutName ?? workoutId ?? 'exercise';
        final parts = <String>[];
        if (newName != null && newName!.isNotEmpty && newName != orig) {
          parts.add('→ "$newName"');
        }
        if (sets != null || reps != null) {
          parts.add('${sets ?? '?'} × ${reps ?? '?'}');
        }
        if (rpe != null) {
          parts.add(rpe!.isEmpty ? 'clear RPE' : 'RPE $rpe');
        }
        final detail = parts.isNotEmpty ? ' (${parts.join(', ')})' : '';
        return 'Edit "$orig" in $target$detail';
      case AiWorkoutActionType.deleteWorkout:
        return 'Remove "${workoutName ?? workoutId ?? 'exercise'}" from ${dayName ?? dayId ?? 'day'}';
      case AiWorkoutActionType.addDivider:
        final label = (newName ?? workoutName ?? '').trim();
        return label.isNotEmpty
            ? 'Add divider "$label" in ${dayName ?? dayId ?? 'day'}'
            : 'Add divider in ${dayName ?? dayId ?? 'day'}';
    }
  }

  String? get subtitle {
    if (type == AiWorkoutActionType.addDay && initialWorkouts.isNotEmpty) {
      final names = initialWorkouts
          .take(5)
          .map((w) => w.isDivider ? '— ${w.name}' : '${w.name} (${w.sets}×${w.reps})')
          .join(', ');
      final more = initialWorkouts.length > 5
          ? ' +${initialWorkouts.length - 5} more'
          : '';
      return '$names$more';
    }
    return null;
  }
}

class AiAgentPlanResult {
  final bool success;
  final String message;
  final List<AiWorkoutAction> actions;

  const AiAgentPlanResult({
    required this.success,
    required this.message,
    this.actions = const [],
  });
}

/// Privacy-first Gemini REST client that plans structured workout modifications.
/// - Disabled by default (offline-first).
/// - Sends the user's API key only via the `x-goog-api-key` HTTP header.
/// - Never writes API keys to backups or logs.
/// - Returns proposed [AiWorkoutAction]s for explicit user confirmation before applying.
class GeminiWorkoutAgent {
  static const String defaultModel = 'gemini-3.8-flash';
  static const String apiKeyPortalUrl = 'https://aistudio.google.com/apikey';

  static const List<GeminiModelOption> supportedModels = [
    GeminiModelOption(
      id: 'gemini-3.8-flash',
      label: 'Gemini 3.8 Flash',
      subtitle: 'Recommended • Fast & accurate',
    ),
    GeminiModelOption(
      id: 'gemini-3.5-flash-lite',
      label: 'Gemini 3.5 Flash-Lite',
      subtitle: 'Fastest • Lowest latency',
    ),
    GeminiModelOption(
      id: 'gemini-4-hydrogen',
      label: 'Gemini 4 Hydrogen',
      subtitle: 'Newest • Deeper reasoning',
    ),
  ];

  static GeminiModelOption optionFor(String? raw) {
    final String id = normalizeModel(raw);
    return supportedModels.firstWhere(
      (m) => m.id == id,
      orElse: () => supportedModels.first,
    );
  }

  static const int _maxResponseBytes = 2 * 1024 * 1024; // 2 MB
  static const int _maxActions = 40;
  static const int _maxInitialWorkouts = 30;
  static const Duration _connectTimeout = Duration(seconds: 15);
  static const Duration _requestTimeout = Duration(seconds: 60);

  static String normalizeModel(String? raw) {
    final clean = raw?.trim() ?? '';
    if (supportedModels.any((m) => m.id == clean)) return clean;
    return defaultModel;
  }

  static String _redactKey(String text, String apiKey) {
    if (apiKey.isEmpty) return text;
    return text.replaceAll(apiKey, '[REDACTED]');
  }

  static String _buildWorkoutContext(WorkoutState state) {
    final compactDays = state.days.map((d) => {
          'id': d.id,
          'name': d.name,
          'scheduledDays': d.scheduledDays,
          'workouts': d.workouts.map((w) => {
                'id': w.id,
                'name': w.name,
                'isDivider': w.isDivider,
                if (!w.isDivider) 'sets': w.sets,
                if (!w.isDivider) 'reps': w.reps,
                if (!w.isDivider && w.rpe != null && w.rpe!.isNotEmpty) 'rpe': w.rpe,
              }).toList(),
        }).toList();
    return jsonEncode({
      'weightUnit': state.isKg ? 'kg' : 'lbs',
      'days': compactDays,
    });
  }

  static const String _systemInstruction =
      'You are the workout planner assistant inside the My Workouts app. '
      'Modify existing workout days/exercises or create/delete them strictly as a single JSON object matching this exact schema (no markdown fences, no extra keys):\n'
      '{"reply":"brief friendly summary","actions":[{'
      '"type":"add_day|rename_day|delete_day|set_schedule|add_workout|update_workout|delete_workout|add_divider",'
      '"dayId":"exact existing id if modifying/deleting",'
      '"dayName":"exact existing name or new day name",'
      '"newName":"new title for add_day, rename_day, update_workout, or add_divider",'
      '"workoutId":"exact existing id if modifying/deleting workout",'
      '"workoutName":"exercise name",'
      '"sets":3,"reps":10,"rpe":"optional string; empty string only to clear on update_workout",'
      '"scheduledDays":[1,3,5],'
      '"initialWorkouts":[{"name":"Exercise","sets":3,"reps":10,"rpe":"optional","isDivider":false}]'
      '}]}\n'
      'Rules:\n'
      '- Include only fields relevant to each action (omit unused optional fields).\n'
      '- Use exact dayId/workoutId values from the provided schedule whenever referencing existing items.\n'
      '- Weekdays use integers 1=Mon, 2=Tue, 3=Wed, 4=Thu, 5=Fri, 6=Sat, 7=Sun.\n'
      '- Keep sets between 1 and 12 and reps between 1 and 100 unless explicitly requested otherwise.\n'
      '- For add_day, put the day title in newName (or dayName) and optionally include initialWorkouts and scheduledDays.\n'
      '- For rename_day, put the target in dayId/dayName and the new title in newName.\n'
      '- For delete_day, specify dayId and dayName.\n'
      '- Only perform what the user asks.';

  /// Builds the Gemini `generateContent` JSON request payload.
  /// Intentionally uses JSON mode (`responseMimeType: application/json`) without
  /// `responseSchema` and sets `thinkingLevel: 'low'` to avoid slow constrained
  /// decoding and excessive default reasoning latency on Gemini 3.x Flash models.
  @visibleForTesting
  static Map<String, dynamic> buildRequestPayload({
    required WorkoutState appState,
    required String prompt,
  }) =>
      {
        'system_instruction': {
          'parts': [
            {'text': _systemInstruction},
          ],
        },
        'contents': [
          {
            'role': 'user',
            'parts': [
              {
                'text': 'Current workout schedule JSON:\n'
                    '${_buildWorkoutContext(appState)}\n\n'
                    'User request:\n$prompt',
              },
            ],
          },
        ],
        'generationConfig': {
          'responseMimeType': 'application/json',
          'thinkingConfig': {
            'thinkingLevel': normalizeModel(appState.geminiModel) == 'gemini-3.5-flash-lite'
                ? 'minimal'
                : 'low',
            'includeThoughts': false,
          },
        },
      };

  /// Extracts the first non-thought text payload from a Gemini response envelope,
  /// stripping optional markdown code fences if present.
  @visibleForTesting
  static String? extractResponseText(Map<dynamic, dynamic> envelope) {
    final candidates = envelope['candidates'];
    if (candidates is! List || candidates.isEmpty || candidates.first is! Map) {
      return null;
    }
    final content = (candidates.first as Map)['content'];
    final parts = content is Map ? content['parts'] : null;
    if (parts is! List || parts.isEmpty) return null;

    String? text;
    for (final part in parts) {
      if (part is! Map) continue;
      if (part['thought'] == true) continue;
      final candidate = part['text']?.toString();
      if (candidate != null && candidate.trim().isNotEmpty) {
        text = candidate.trim();
        break;
      }
    }
    if (text == null) return null;
    if (text.startsWith('```')) {
      final firstNewline = text.indexOf('\n');
      final lastFence = text.lastIndexOf('```');
      if (firstNewline != -1 && lastFence > firstNewline) {
        text = text.substring(firstNewline + 1, lastFence).trim();
      }
    }
    return text.isEmpty ? null : text;
  }

  @visibleForTesting
  static String formatNetworkError(
    Object error, {
    required int elapsedMs,
  }) {
    if (error is TimeoutException) {
      final int secs = (elapsedMs / 1000).round().clamp(1, 999);
      return 'Gemini took too long to respond (${secs}s). Please try again or switch model in Settings.';
    }
    if (error is HandshakeException || error is TlsException) {
      return 'Secure connection to Gemini failed. Check your device date/time and network.';
    }
    if (error is SocketException) {
      return 'Could not connect to Gemini. Check your Wi-Fi or mobile data and try again.';
    }
    if (error is FormatException) {
      return 'Gemini returned malformed JSON. Please try again.';
    }
    return 'Could not reach Gemini. Please try again.';
  }

  static bool _isInvalidApiKeyError(Uint8List rawBytes) {
    try {
      final dynamic decoded = jsonDecode(utf8.decode(rawBytes));
      if (decoded is! Map) return false;
      final dynamic err = decoded['error'];
      if (err is! Map) return false;
      final dynamic details = err['details'];
      if (details is List) {
        for (final item in details) {
          if (item is Map && item['reason'] == 'API_KEY_INVALID') return true;
        }
      }
      final String msg = err['message']?.toString().toLowerCase() ?? '';
      return msg.contains('api key not valid');
    } catch (_) {
      return false;
    }
  }

  static Future<Uint8List?> _readCapped(HttpClientResponse response) async {
    if (response.contentLength > _maxResponseBytes) return null;
    final BytesBuilder builder = BytesBuilder(copy: false);
    int total = 0;
    await for (final chunk in response.timeout(_requestTimeout)) {
      total += chunk.length;
      if (total > _maxResponseBytes) return null;
      builder.add(chunk);
    }
    return builder.takeBytes();
  }

  static Future<AiAgentPlanResult> planChanges({
    required WorkoutState appState,
    required String prompt,
  }) async {
    final String apiKey = appState.geminiApiKey.trim();
    if (!appState.aiAgentEnabled) {
      return const AiAgentPlanResult(
        success: false,
        message: 'AI Workout Agent is disabled. Enable it in Settings first.',
      );
    }
    if (apiKey.isEmpty) {
      return const AiAgentPlanResult(
        success: false,
        message: 'Add your Gemini API key in Settings before using the AI Agent.',
      );
    }
    final String trimmedPrompt = prompt.trim();
    if (trimmedPrompt.isEmpty) {
      return const AiAgentPlanResult(
        success: false,
        message: 'Describe the workout changes you want to make.',
      );
    }
    if (trimmedPrompt.length > 2000) {
      return const AiAgentPlanResult(
        success: false,
        message: 'Prompt is too long (max 2000 characters).',
      );
    }

    final String model = normalizeModel(appState.geminiModel);
    final Uri uri = Uri.https(
      'generativelanguage.googleapis.com',
      '/v1beta/models/$model:generateContent',
    );

    final String requestBody = jsonEncode(
      buildRequestPayload(appState: appState, prompt: trimmedPrompt),
    );

    final Stopwatch stopwatch = Stopwatch()..start();
    String phase = 'connect';
    final HttpClient client = HttpClient()..connectionTimeout = _connectTimeout;
    try {
      final HttpClientRequest req =
          await client.postUrl(uri).timeout(_connectTimeout);
      phase = 'send';
      req.headers.set(HttpHeaders.contentTypeHeader, 'application/json; charset=UTF-8');
      req.headers.set('x-goog-api-key', apiKey);
      final List<int> bodyBytes = utf8.encode(requestBody);
      req.headers.contentLength = bodyBytes.length;
      req.add(bodyBytes);

      final HttpClientResponse resp = await req.close().timeout(_requestTimeout);
      phase = 'read';
      final Uint8List? rawBytes = await _readCapped(resp);
      if (rawBytes == null) {
        return const AiAgentPlanResult(
          success: false,
          message: 'Response exceeded the safe size limit.',
        );
      }

      if (resp.statusCode < 200 || resp.statusCode >= 300) {
        if (resp.statusCode == 400) {
          if (_isInvalidApiKeyError(rawBytes)) {
            return const AiAgentPlanResult(
              success: false,
              message: 'Invalid Gemini API key (HTTP 400). Verify your key in Settings.',
            );
          }
          return const AiAgentPlanResult(
            success: false,
            message: 'Gemini rejected the request (HTTP 400). Verify your API key and model.',
          );
        }
        if (resp.statusCode == 401 || resp.statusCode == 403) {
          return AiAgentPlanResult(
            success: false,
            message: 'Invalid or unauthorized Gemini API key (HTTP ${resp.statusCode}).',
          );
        }
        if (resp.statusCode == 404) {
          return AiAgentPlanResult(
            success: false,
            message: 'Model "$model" was not found (HTTP 404). Try switching model in Settings.',
          );
        }
        if (resp.statusCode == 429) {
          return const AiAgentPlanResult(
            success: false,
            message: 'Rate limit or quota reached (HTTP 429). Please wait and try again.',
          );
        }
        return AiAgentPlanResult(
          success: false,
          message: 'Gemini API error (HTTP ${resp.statusCode}). Please try again.',
        );
      }

      final dynamic envelope = jsonDecode(utf8.decode(rawBytes));
      if (envelope is! Map) {
        return const AiAgentPlanResult(
          success: false,
          message: 'Unexpected response format from Gemini.',
        );
      }
      final candidates = envelope['candidates'];
      if (candidates is! List || candidates.isEmpty || candidates.first is! Map) {
        return const AiAgentPlanResult(
          success: false,
          message: 'Gemini did not return any plan. Try rephrasing your request.',
        );
      }
      final String? textJson = extractResponseText(envelope);
      if (textJson == null) {
        return const AiAgentPlanResult(
          success: false,
          message: 'Gemini returned empty JSON instructions.',
        );
      }

      final dynamic parsed = jsonDecode(textJson);
      if (parsed is! Map) {
        return const AiAgentPlanResult(
          success: false,
          message: 'Gemini returned an invalid action plan.',
        );
      }
      final String reply = (parsed['reply']?.toString() ?? 'Plan ready.').trim();
      final List<AiWorkoutAction> actions = _parseActions(parsed['actions']);
      return AiAgentPlanResult(
        success: true,
        message: reply.isNotEmpty ? reply : 'Plan ready.',
        actions: actions,
      );
    } catch (e) {
      if (kDebugMode) {
        debugPrint(
          'GeminiWorkoutAgent error '
          '(phase=$phase, model=$model, elapsedMs=${stopwatch.elapsedMilliseconds}): '
          '${_redactKey(e.runtimeType.toString(), apiKey)}',
        );
      }
      return AiAgentPlanResult(
        success: false,
        message: formatNetworkError(e, elapsedMs: stopwatch.elapsedMilliseconds),
      );
    } finally {
      stopwatch.stop();
      client.close(force: true);
    }
  }

  static String? _cleanText(dynamic raw, {int maxLen = 120}) {
    if (raw == null) return null;
    final s = raw.toString().trim();
    if (s.isEmpty) return null;
    return s.length > maxLen ? s.substring(0, maxLen) : s;
  }

  static int? _cleanInt(dynamic raw, {int min = 1, int max = 1000}) {
    if (raw is! num || !raw.isFinite) return null;
    return raw.toInt().clamp(min, max);
  }

  static List<int> _cleanWeekdays(dynamic raw) {
    if (raw is! List) return const [];
    return raw
        .whereType<num>()
        .where((n) => n.isFinite)
        .map((n) => n.toInt())
        .where((d) => d >= 1 && d <= 7)
        .toSet()
        .toList()
      ..sort();
  }

  static List<AiWorkoutAction> _parseActions(dynamic rawActions) {
    if (rawActions is! List) return const [];
    final results = <AiWorkoutAction>[];
    for (final raw in rawActions.take(_maxActions)) {
      if (raw is! Map) continue;
      final String typeStr = raw['type']?.toString().trim() ?? '';
      final AiWorkoutActionType? type = switch (typeStr) {
        'add_day' => AiWorkoutActionType.addDay,
        'rename_day' => AiWorkoutActionType.renameDay,
        'delete_day' => AiWorkoutActionType.deleteDay,
        'set_schedule' => AiWorkoutActionType.setSchedule,
        'add_workout' => AiWorkoutActionType.addWorkout,
        'update_workout' => AiWorkoutActionType.updateWorkout,
        'delete_workout' => AiWorkoutActionType.deleteWorkout,
        'add_divider' => AiWorkoutActionType.addDivider,
        _ => null,
      };
      if (type == null) continue;

      final List<WorkoutItem> initialWorkouts = <WorkoutItem>[];
      if (type == AiWorkoutActionType.addDay && raw['initialWorkouts'] is List) {
        for (final item in (raw['initialWorkouts'] as List).take(_maxInitialWorkouts)) {
          if (item is! Map) continue;
          final bool isDivider = item['isDivider'] is bool ? item['isDivider'] as bool : false;
          final String name = _cleanText(item['name'], maxLen: 80) ?? (isDivider ? '' : 'Exercise');
          initialWorkouts.add(
            WorkoutItem(
              id: '',
              name: name,
              sets: isDivider ? 0 : (_cleanInt(item['sets'], min: 1, max: 100) ?? 3),
              reps: isDivider ? 0 : (_cleanInt(item['reps'], min: 1, max: 1000) ?? 10),
              rpe: isDivider ? null : _cleanText(item['rpe'], maxLen: 16),
              isDivider: isDivider,
            ),
          );
        }
      }

      results.add(
        AiWorkoutAction(
          type: type,
          dayId: _cleanText(raw['dayId'], maxLen: 120),
          dayName: _cleanText(raw['dayName'], maxLen: 80),
          newName: _cleanText(raw['newName'], maxLen: 80),
          workoutId: _cleanText(raw['workoutId'], maxLen: 120),
          workoutName: _cleanText(raw['workoutName'], maxLen: 80),
          sets: _cleanInt(raw['sets'], min: 1, max: 100),
          reps: _cleanInt(raw['reps'], min: 1, max: 1000),
          rpe: raw.containsKey('rpe') ? (raw['rpe']?.toString().trim() ?? '') : null,
          scheduledDays: _cleanWeekdays(raw['scheduledDays']),
          initialWorkouts: initialWorkouts,
        ),
      );
    }
    return results;
  }

  static WorkoutDay? _findDay(WorkoutState state, AiWorkoutAction action) {
    if (action.dayId != null) {
      for (final d in state.days) {
        if (d.id == action.dayId) return d;
      }
    }
    if (action.dayName != null) {
      final target = action.dayName!.toLowerCase();
      for (final d in state.days) {
        if (d.name.trim().toLowerCase() == target) return d;
      }
    }
    return null;
  }

  static WorkoutItem? _findWorkout(WorkoutDay day, AiWorkoutAction action) {
    if (action.workoutId != null) {
      for (final w in day.workouts) {
        if (w.id == action.workoutId) return w;
      }
    }
    if (action.workoutName != null) {
      final target = action.workoutName!.toLowerCase();
      for (final w in day.workouts) {
        if (w.name.trim().toLowerCase() == target) return w;
      }
    }
    return null;
  }

  /// Applies approved [actions] to [state] and persists once. Returns number of applied actions.
  static int applyActions(WorkoutState state, List<AiWorkoutAction> actions) {
    int seq = 0;
    final int baseTs = DateTime.now().microsecondsSinceEpoch;
    String nextId(String prefix) => '${prefix}_${baseTs}_${seq++}';

    int applied = 0;
    for (final action in actions) {
      switch (action.type) {
        case AiWorkoutActionType.addDay:
          final String name = action.newName ?? action.dayName ?? 'Workout Day';
          final newItems = action.initialWorkouts
              .map((w) => WorkoutItem(
                    id: nextId('aiw'),
                    name: w.name,
                    sets: w.sets,
                    reps: w.reps,
                    rpe: w.rpe,
                    isDivider: w.isDivider,
                  ))
              .toList();
          state.days.add(
            WorkoutDay(
              id: nextId('aid'),
              name: name,
              workouts: newItems,
              scheduledDays: List<int>.from(action.scheduledDays),
            ),
          );
          applied++;
          break;
        case AiWorkoutActionType.renameDay:
          final day = _findDay(state, action);
          if (day != null && action.newName != null && action.newName!.isNotEmpty) {
            day.name = action.newName!;
            applied++;
          }
          break;
        case AiWorkoutActionType.deleteDay:
          final day = _findDay(state, action);
          if (day != null) {
            state.days.removeWhere((d) => d.id == day.id);
            applied++;
          }
          break;
        case AiWorkoutActionType.setSchedule:
          final day = _findDay(state, action);
          if (day != null) {
            day.scheduledDays = List<int>.from(action.scheduledDays);
            applied++;
          }
          break;
        case AiWorkoutActionType.addWorkout:
          final day = _findDay(state, action);
          if (day != null && action.workoutName != null && action.workoutName!.isNotEmpty) {
            day.workouts.add(
              WorkoutItem(
                id: nextId('aiw'),
                name: action.workoutName!,
                sets: action.sets ?? 3,
                reps: action.reps ?? 10,
                rpe: (action.rpe != null && action.rpe!.isNotEmpty) ? action.rpe : null,
              ),
            );
            applied++;
          }
          break;
        case AiWorkoutActionType.updateWorkout:
          final day = _findDay(state, action);
          if (day == null) break;
          final w = _findWorkout(day, action);
          if (w == null) break;
          if (action.newName != null && action.newName!.isNotEmpty) {
            w.name = action.newName!;
          }
          if (!w.isDivider) {
            if (action.sets != null) w.sets = action.sets!;
            if (action.reps != null) w.reps = action.reps!;
            if (action.rpe != null) {
              w.rpe = action.rpe!.isEmpty ? null : action.rpe;
            }
          }
          applied++;
          break;
        case AiWorkoutActionType.deleteWorkout:
          final day = _findDay(state, action);
          if (day == null) break;
          final w = _findWorkout(day, action);
          if (w != null) {
            day.workouts.removeWhere((item) => item.id == w.id);
            applied++;
          }
          break;
        case AiWorkoutActionType.addDivider:
          final day = _findDay(state, action);
          if (day != null) {
            day.workouts.add(
              WorkoutItem(
                id: nextId('aiw'),
                name: action.newName ?? action.workoutName ?? '',
                sets: 0,
                reps: 0,
                isDivider: true,
              ),
            );
            applied++;
          }
          break;
      }
    }

    if (applied > 0) {
      state.commitBulkWorkoutChanges();
    }
    return applied;
  }
}
