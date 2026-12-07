import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:uffmobileplus/app/config/secrets.dart';
import 'package:uffmobileplus/app/modules/internal_modules/user/data/models/user_data.dart';
import 'package:http/http.dart' as http;
import 'package:uffmobileplus/app/data/services/crash_reporter.dart';

class GoogleService {
  Future<GdiGroupsGoogle> getGdiGroupsGoogle(String token, String email) async {
    try {
      DateTime now = DateTime.now();
      Uri url = Uri.https(
        Secrets.gdiGroupsGoogleHost,
        Secrets.gdiGroupsGooglePath,
        {'email': email},
      );

      final response = await http.get(
        url,
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $token',
        },
      );

      if (response.statusCode == 200) {
        final jsonData = json.decode(response.body);
        List<GdiGroups> gdiGroups = (jsonData['groups'].toList() as List)
            .map((group) => GdiGroups.fromJson(group))
            .toList();
        GdiGroupsGoogle gdiGroupsGoogle = GdiGroupsGoogle(now, gdiGroups);
        debugPrint(
          "Grupos GDI obtidos com sucesso: ${gdiGroupsGoogle.gdiGroups}",
        );
        return gdiGroupsGoogle;
      } else {
        throw Exception('Falha ao buscar grupos GDI: ${response.statusCode}');
      }
    } catch (e, s) {
      CrashReporter.recordError(e, s, reason: 'buscar grupos gdi google');
      debugPrint("Erro ao obter grupos GDI: $e");
      return GdiGroupsGoogle(DateTime.now(), []);
    }
  }

  /// Busca todos os membros de um grupo Google.
  /// 
  /// Retorna a lista bruta de membros (Map) conforme retornado pela API.
  /// Cada membro possui: id, email, role, type (USER ou GROUP), status.
  Future<List<Map<String, dynamic>>> getGroupEntities(String token, String groupEmail) async {
    try {
      Uri url = Uri.https(Secrets.gdiGroupsGoogleHost, Secrets.gdiGroupMembers, {'email': groupEmail});

      final response = await http.get(
        url,
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $token',
        },
      );

      if (response.statusCode == 200) {
        // Não imprimir o corpo: é a lista de e-mails do grupo.
        final jsonData = json.decode(response.body);
        //debugPrint("Membros do grupo $groupEmail obtidos com sucesso:");
        final List<dynamic> members = jsonData['members'] as List;
        return members.cast<Map<String, dynamic>>();
      } else {
        throw Exception('Falha ao buscar membros do grupo: ${response.statusCode}');
      }
    } catch (e, s) {
      CrashReporter.recordError(e, s, reason: 'buscar membros de grupo google');
      debugPrint("Erro ao obter membros do grupo $groupEmail: $e");
      return [];
    }
  }
}
