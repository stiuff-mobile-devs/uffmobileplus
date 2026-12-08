import 'package:flutter/material.dart';
import 'package:get/get_utils/src/extensions/internacionalization.dart';
import 'package:intl/intl.dart';

class Campus {
  final String name;
  final double? latitude;
  final double? longitude;
  final String address;
  final String? iconImgPath;
  final String? panelImgPath;
  final LocationColor colorId;

  Campus({
    required this.name,
    this.latitude,
    this.longitude,
    required this.address,
    this.iconImgPath,
    this.panelImgPath,
    required this.colorId,
  });

  /// Os RUs, na ordem padrão da lista.
  static final List<Campus> todos = [
    Campus(
      name: 'Gragoatá',
      address: 'R. Prof. Marcos Waldemar de Freitas Reis',
      latitude: -22.89874728234421,
      longitude: -43.13222613102928,
      colorId: LocationColor.orange,
      iconImgPath: 'assets/restaurant/img/gr.png',
      panelImgPath: 'assets/restaurant/img/gr-banner.png',
    ),
    Campus(
      name: 'Praia Vermelha',
      address: 'R. Passo da Pátria, 152-470',
      latitude: -22.90532486896256,
      longitude: -43.13205992739933,
      colorId: LocationColor.green,
      iconImgPath: 'assets/restaurant/img/pv.png',
      panelImgPath: 'assets/restaurant/img/pv-banner.png',
    ),
    Campus(
      name: 'Reitoria',
      address: 'R. Miguel de Frias, 9',
      latitude: -22.903100458336205,
      longitude: -43.11663976801507,
      colorId: LocationColor.red,
      iconImgPath: 'assets/restaurant/img/re.png',
      panelImgPath: 'assets/restaurant/img/re-banner.png',
    ),
    Campus(
      name: 'Veterinária',
      address: 'Av. Alm. Ary Parreiras, 507',
      latitude: -22.90557897632478,
      longitude: -43.09826157388613,
      colorId: LocationColor.blue,
      iconImgPath: 'assets/restaurant/img/ve.png',
      panelImgPath: 'assets/restaurant/img/ve-banner.png',
    ),
    Campus(
      name: 'HUAP',
      address: 'Av. Marquês do Paraná, 303',
      latitude: -22.895181826741158,
      longitude: -43.11204116153949,
      colorId: LocationColor.purple,
      iconImgPath: 'assets/restaurant/img/hu.png',
      panelImgPath: 'assets/restaurant/img/hu-banner.png',
    ),
  ];

  /// Hora e minuto em que o turno termina no RU, ou `null` se o RU não serve
  /// aquele turno (ex.: Reitoria não tem jantar). [almoco] = `true` para o
  /// almoço. Vem dos horários de [getSchedule].
  static ({int hora, int minuto})? fimDoTurno(String sigla,
          {required bool almoco}) =>
      _horaDoHorario(sigla, almoco ? 1 : 3);

  /// Hora e minuto em que o turno começa no RU, ou `null` se o RU não serve
  /// aquele turno. Vem dos horários de [getSchedule].
  static ({int hora, int minuto})? inicioDoTurno(String sigla,
          {required bool almoco}) =>
      _horaDoHorario(sigla, almoco ? 0 : 2);

  static ({int hora, int minuto})? _horaDoHorario(String sigla, int indice) {
    final texto = getSchedule(sigla)[indice];
    if (texto == 'null' || texto.length < 16) return null;
    final hora = int.tryParse(texto.substring(11, 13));
    final minuto = int.tryParse(texto.substring(14, 16));
    if (hora == null || minuto == null) return null;
    return (hora: hora, minuto: minuto);
  }

  String get shortAddress {
    const int maxLength = 30;
    return address.length <= maxLength
        ? address
        : '${address.substring(0, maxLength)}...';
  }

  static String getShift(DateTime date) {
    switch (date.hour) {
      case (11):
        return 'almoco'.tr;
      case (12):
        return 'almoco'.tr;
      case (17):
        return 'jantar'.tr;
      default:
        return 'undefined';
    }
  }

  static bool isActive(String sigla) {
    DateFormat('yyyy-MM-dd').format(DateTime.now());
    // DateTime curDateTime = DateTime.parse("$formattedDate 13:30:00");
    DateTime curDateTime = DateTime.now();
    if (curDateTime.weekday == 6 || curDateTime.weekday == 7) return false;
    switch (sigla) {
      case "gr":
        if (curDateTime.isAfter(DateTime.parse(getSchedule('gr')[0])) &&
            curDateTime.isBefore(DateTime.parse(getSchedule('gr')[1]))) {
          return true;
        }
        if (curDateTime.hour >= DateTime.parse(getSchedule('gr')[2]).hour &&
            curDateTime.hour < DateTime.parse(getSchedule('gr')[3]).hour) {
          return true;
        }
        return false;
      case "pv":
        if ((curDateTime.hour >= DateTime.parse(getSchedule('pv')[0]).hour &&
                curDateTime.hour < DateTime.parse(getSchedule('pv')[1]).hour) ||
            (curDateTime.hour >= DateTime.parse(getSchedule('pv')[2]).hour &&
                curDateTime.hour < DateTime.parse(getSchedule('pv')[3]).hour)) {
          return true;
        }
        return false;
      case "re":
        if (curDateTime.hour >= DateTime.parse(getSchedule('re')[0]).hour &&
            curDateTime.hour < DateTime.parse(getSchedule('re')[1]).hour) {
          return true;
        }
        return false;
      case "ve":
        if (curDateTime.hour >= DateTime.parse(getSchedule('ve')[0]).hour &&
            curDateTime.hour < DateTime.parse(getSchedule('ve')[1]).hour) {
          return true;
        }
        return false;
      case "hu":
        if (curDateTime.hour >= DateTime.parse(getSchedule('hu')[0]).hour &&
            curDateTime.hour < DateTime.parse(getSchedule('hu')[1]).hour) {
          return true;
        }
        return false;
      default:
        return false;
    }
  }

  static List<String> getSchedule(String sigla) {
    String formattedDate = DateFormat('yyyy-MM-dd').format(DateTime.now());
    switch (sigla) {
      case "gr":
        return [
          '$formattedDate 11:15:00',
          '$formattedDate 14:30:00',
          '$formattedDate 17:00:00',
          '$formattedDate 19:00:00'
        ];
      case "pv":
        return [
          '$formattedDate 12:00:00',
          '$formattedDate 14:00:00',
          '$formattedDate 17:00:00',
          '$formattedDate 19:00:00'
        ];
      case "re":
        return [
          '$formattedDate 12:00:00',
          '$formattedDate 14:00:00',
          'null',
          'null'
        ];
      case "ve":
        return [
          '$formattedDate 12:00:00',
          '$formattedDate 14:00:00',
          'null',
          'null'
        ];
      case "hu":
        return [
          '$formattedDate 12:00:00',
          '$formattedDate 14:00:00',
          'null',
          'null'
        ];
      default:
        return ['null', 'null', 'null', 'null'];
    }
  }

  static Color getColor(String sigla) {
    switch (sigla) {
      case "gr":
        return Colors.orange;
      case "pv":
        return Colors.green;
      case "re":
        return Colors.red;
      case "ve":
        return Colors.blue;
      case "hu":
        return Colors.purple;
      default:
        return Colors.transparent;
    }
  }

  static String getName(String sigla) {
    switch (sigla) {
      case "gr":
        return 'Gragoatá';
      case "pv":
        return 'Praia Vermelha';
      case "re":
        return 'Reitoria';
      case "ve":
        return 'Veterinária';
      case "hu":
        return 'HUAP';
      default:
        return '';
    }
  }

  static String getSigla(String campus) {
    switch (campus) {
      case "Gragoatá":
        return 'gr';
      case "Praia Vermelha":
        return 'pv';
      case "Reitoria":
        return 're';
      case "Veterinária":
        return 've';
      case "HUAP":
        return 'hu';
      default:
        return '';
    }
  }
}

enum LocationColor {
  orange, // Gragoatá
  green, // Praia Vermelha
  red, // Reitoria
  blue, // Veterinária
  purple, // HUAP
}

extension LocationColorExtension on LocationColor {
  String get shouldReference {
    switch (this) {
      case LocationColor.orange:
        return 'Gragoatá';
      case LocationColor.green:
        return 'Praia Vermelha';
      case LocationColor.red:
        return 'Reitoria';
      case LocationColor.blue:
        return 'Veterinária';
      case LocationColor.purple:
        return 'HUAP';
      default:
        return '';
    }
  }

  Color get color {
    switch (this) {
      case LocationColor.orange:
        return Colors.orange;
      case LocationColor.green:
        return Colors.green;
      case LocationColor.red:
        return Colors.red;
      case LocationColor.blue:
        return Colors.blue;
      case LocationColor.purple:
        return Colors.purple;
      default:
        return Colors.transparent;
    }
  }
}
