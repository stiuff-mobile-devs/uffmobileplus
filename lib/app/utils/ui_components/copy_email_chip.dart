import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';

/// Chip que copia um e-mail e mostra a confirmação no próprio chip (um
/// snackbar ficaria escondido atrás de um diálogo).
class CopyEmailChip extends StatefulWidget {
  final String email;
  const CopyEmailChip({super.key, required this.email});

  @override
  State<CopyEmailChip> createState() => _CopyEmailChipState();
}

class _CopyEmailChipState extends State<CopyEmailChip> {
  bool _copied = false;

  Future<void> _copy() async {
    await Clipboard.setData(ClipboardData(text: widget.email));
    if (!mounted) return;
    setState(() => _copied = true);
  }

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white.withValues(alpha: 0.08),
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: _copy,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 14),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                _copied ? Icons.check_rounded : Icons.copy_rounded,
                color: _copied ? Colors.greenAccent : Colors.white70,
                size: 18,
              ),
              const SizedBox(width: 8),
              Flexible(
                child: Text(
                  _copied ? 'email_copiado_area_transferencia'.tr : widget.email,
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
