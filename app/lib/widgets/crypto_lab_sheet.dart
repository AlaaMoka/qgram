import 'package:flutter/material.dart';
import '../models/models.dart';
import '../services/chat_controller.dart';
import '../theme/app_theme.dart';
import 'safety_grid.dart';

/// Interactive 4-tier Post-Quantum Encryption Lab, tier switcher, Safety Grid verifier,
/// and LIVE benchmark runner comparing Go 1.24 crypto/mlkem + Pure-Dart pqcrypto!
class CryptoLabDialog extends StatefulWidget {
  final ChatController controller;
  final QChat chat;

  const CryptoLabDialog({super.key, required this.controller, required this.chat});

  @override
  State<CryptoLabDialog> createState() => _CryptoLabDialogState();
}

class _CryptoLabDialogState extends State<CryptoLabDialog> {
  late CryptoTier _selectedTier;
  late int _burnSec;
  final _sampleCtrl = TextEditingController(text: 'مرحباً! رسالة مقاومة للحوسبة الكمية ⚛️');

  @override
  void initState() {
    super.initState();
    _selectedTier = widget.chat.cryptoTier;
    _burnSec = widget.chat.burnSeconds;
  }

  @override
  void dispose() {
    _sampleCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.controller;
    final p = c.palette;
    final ar = c.isArabic;
    final peer = c.userForChat(widget.chat);

    return AnimatedBuilder(
      animation: c,
      builder: (_, __) {
        return Dialog(
          backgroundColor: Colors.transparent,
          insetPadding: const EdgeInsets.all(20),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 740, maxHeight: 780),
            child: Container(
              decoration: BoxDecoration(
                color: p.bgSidebar,
                borderRadius: BorderRadius.circular(28),
                border: Border.all(color: p.border),
                boxShadow: [BoxShadow(color: _selectedTier.colorA.withValues(alpha: 0.22), blurRadius: 40)],
              ),
              child: Column(
                children: [
                  // Header
                  Container(
                    padding: const EdgeInsets.fromLTRB(22, 18, 16, 16),
                    decoration: BoxDecoration(
                      border: Border(bottom: BorderSide(color: p.border)),
                      gradient: LinearGradient(
                        colors: [_selectedTier.colorA.withValues(alpha: 0.16), Colors.transparent],
                      ),
                    ),
                    child: Row(
                      children: [
                        Container(
                          width: 42,
                          height: 42,
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(14),
                            gradient: _selectedTier.gradient,
                          ),
                          child: Icon(_selectedTier.icon, color: Colors.white),
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                ar ? 'مختبر التشفير وما بعد الكوانتم (Crypto Lab)' : 'QGram Post-Quantum Crypto Lab',
                                style: TextStyle(color: p.textPrimary, fontSize: 17, fontWeight: FontWeight.w800),
                              ),
                              Text(
                                ar
                                    ? '4 أنظمة تشفير حقيقية — بينها FIPS 203 ML-KEM-768 و ML-KEM-1024 المزدوج'
                                    : '4 real cryptographic suites incl. FIPS 203 ML-KEM-768 & ML-KEM-1024 Cascade',
                                style: TextStyle(color: p.textSecondary, fontSize: 12),
                              ),
                            ],
                          ),
                        ),
                        IconButton(
                          icon: Icon(Icons.close_rounded, color: p.textSecondary),
                          onPressed: () => Navigator.pop(context),
                        ),
                      ],
                    ),
                  ),
                  Expanded(
                    child: ListView(
                      padding: const EdgeInsets.all(20),
                      children: [
                        // 4 Tier selector cards
                        Text(
                          ar ? 'اختر مستوى تشفير هذه المحادثة:' : 'Select encryption tier for this chat:',
                          style: TextStyle(color: p.textPrimary, fontWeight: FontWeight.w700, fontSize: 14),
                        ),
                        const SizedBox(height: 12),
                        ...CryptoTier.values.map((tier) {
                          final selected = _selectedTier == tier;
                          return Padding(
                            padding: const EdgeInsets.only(bottom: 10),
                            child: InkWell(
                              onTap: () => setState(() => _selectedTier = tier),
                              borderRadius: BorderRadius.circular(18),
                              child: AnimatedContainer(
                                duration: const Duration(milliseconds: 180),
                                padding: const EdgeInsets.all(14),
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(18),
                                  color: selected ? tier.colorA.withValues(alpha: 0.14) : p.bgSurface,
                                  border: Border.all(
                                    color: selected ? tier.colorA : p.border,
                                    width: selected ? 1.8 : 1,
                                  ),
                                ),
                                child: Row(
                                  children: [
                                    Container(
                                      width: 40,
                                      height: 40,
                                      decoration: BoxDecoration(shape: BoxShape.circle, gradient: tier.gradient),
                                      child: Icon(tier.icon, color: Colors.white, size: 20),
                                    ),
                                    const SizedBox(width: 14),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          Row(
                                            children: [
                                              Flexible(
                                                child: Text(
                                                  tier.fullName(ar),
                                                  style: TextStyle(color: p.textPrimary, fontWeight: FontWeight.w700, fontSize: 13.5),
                                                ),
                                              ),
                                              if (tier.isQuantumSafe) ...[
                                                const SizedBox(width: 8),
                                                Container(
                                                  padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                                                  decoration: BoxDecoration(
                                                    gradient: tier.gradient,
                                                    borderRadius: BorderRadius.circular(8),
                                                  ),
                                                  child: Text(
                                                    tier == CryptoTier.phantomVault ? 'NIST-5 PQ' : 'PQ SAFE',
                                                    style: const TextStyle(color: Colors.white, fontSize: 9.5, fontWeight: FontWeight.w800),
                                                  ),
                                                ),
                                              ],
                                            ],
                                          ),
                                          const SizedBox(height: 4),
                                          Text(tier.description(ar), style: TextStyle(color: p.textSecondary, fontSize: 12, height: 1.35)),
                                        ],
                                      ),
                                    ),
                                    Radio<CryptoTier>(
                                      value: tier,
                                      groupValue: _selectedTier,
                                      activeColor: tier.colorA,
                                      onChanged: (v) {
                                        if (v != null) setState(() => _selectedTier = v);
                                      },
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          );
                        }),
                        const SizedBox(height: 10),
                        // Burn timer selector
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            Text(ar ? 'مؤقت التدمير التلقائي:' : 'Self-destruct timer:', style: TextStyle(color: p.textSecondary, fontSize: 13, fontWeight: FontWeight.w600)),
                            for (final s in [0, 10, 30, 60, 300])
                              ChoiceChip(
                                label: Text(s == 0 ? (ar ? 'إيقاف' : 'Off') : '${s}s'),
                                selected: _burnSec == s,
                                selectedColor: _selectedTier.colorA.withValues(alpha: 0.35),
                                onSelected: (_) => setState(() => _burnSec = s),
                              ),
                          ],
                        ),
                        const SizedBox(height: 18),
                        // Visual Safety Grid fingerprint card
                        Container(
                          padding: const EdgeInsets.all(16),
                          decoration: BoxDecoration(
                            color: p.bgSurface,
                            borderRadius: BorderRadius.circular(20),
                            border: Border.all(color: p.border),
                          ),
                          child: Row(
                            children: [
                              SafetyGrid(
                                values: peer?.safetyGrid ?? const [1, 4, 7, 9, 2, 11, 13, 5, 6, 8, 12, 3, 14, 10, 0, 15],
                                size: 92,
                                colorA: _selectedTier.colorA,
                                colorB: _selectedTier.colorB,
                              ),
                              const SizedBox(width: 16),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      ar ? 'بصمة التحقق المرئية (Safety Grid)' : 'Visual Key Fingerprint (Safety Grid)',
                                      style: TextStyle(color: p.textPrimary, fontWeight: FontWeight.w700, fontSize: 14),
                                    ),
                                    const SizedBox(height: 6),
                                    SelectableText(
                                      peer?.fingerprint.isNotEmpty == true ? peer!.fingerprint : 'a412 d88f 33b1 99c0 65e7 110a 44fb 8c2e',
                                      style: TextStyle(fontFamily: 'monospace', fontSize: 12.5, color: _selectedTier.colorB, fontWeight: FontWeight.w600),
                                    ),
                                    const SizedBox(height: 6),
                                    Text(
                                      ar
                                          ? 'قارن المربعات والأرقام مع الطرف الآخر للتأكد من عدم وجود هجوم وسيط (MITM).'
                                          : 'Compare this identicon grid with your peer to verify zero man-in-the-middle interception.',
                                      style: TextStyle(color: p.textMuted, fontSize: 11.5),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 18),
                        // Live Benchmark Section
                        Container(
                          padding: const EdgeInsets.all(16),
                          decoration: BoxDecoration(
                            color: p.bgSurface,
                            borderRadius: BorderRadius.circular(20),
                            border: Border.all(color: p.border),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Icon(Icons.speed_rounded, color: p.accentSecondary, size: 20),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Text(
                                      ar ? 'اختبار سرعة التشفير الحقيقي (Go + Dart PQ)' : 'Live Cryptography Benchmark (Go + Dart PQ)',
                                      style: TextStyle(color: p.textPrimary, fontWeight: FontWeight.w700, fontSize: 14),
                                    ),
                                  ),
                                  ElevatedButton.icon(
                                    onPressed: c.benchmarking ? null : () => c.runBenchmarks(_sampleCtrl.text),
                                    style: ElevatedButton.styleFrom(
                                      backgroundColor: p.accent,
                                      foregroundColor: Colors.white,
                                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                                    ),
                                    icon: c.benchmarking
                                        ? const SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                                        : const Icon(Icons.play_arrow_rounded, size: 18),
                                    label: Text(ar ? 'تشغيل الآن' : 'Run Now'),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 10),
                              TextField(
                                controller: _sampleCtrl,
                                style: TextStyle(color: p.textPrimary, fontSize: 13),
                                decoration: InputDecoration(
                                  filled: true,
                                  fillColor: p.bgInput,
                                  hintText: ar ? 'نص التجربة...' : 'Sample plaintext...',
                                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
                                  isDense: true,
                                ),
                              ),
                              if (c.serverBench.isNotEmpty) ...[
                                const SizedBox(height: 14),
                                Text(
                                  'Go 1.24 Server (stdlib crypto/mlkem FIPS 203):',
                                  style: TextStyle(color: p.accentSecondary, fontWeight: FontWeight.w700, fontSize: 12),
                                ),
                                const SizedBox(height: 6),
                                ...c.serverBench.map((b) => _benchRow(b, p)),
                              ],
                              if (c.localBench.isNotEmpty) ...[
                                const SizedBox(height: 12),
                                Text(
                                  'Client-Side Dart (pqcrypto ML-KEM + cryptography):',
                                  style: TextStyle(color: const Color(0xFFA78BFA), fontWeight: FontWeight.w700, fontSize: 12),
                                ),
                                const SizedBox(height: 6),
                                ...c.localBench.map((b) => _benchRow(b, p)),
                              ],
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  // Footer Save button
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(border: Border(top: BorderSide(color: p.border))),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        TextButton(
                          onPressed: () => Navigator.pop(context),
                          child: Text(ar ? 'إلغاء' : 'Cancel', style: TextStyle(color: p.textSecondary)),
                        ),
                        const SizedBox(width: 10),
                        ElevatedButton.icon(
                          onPressed: () async {
                            await c.setChatCryptoTier(widget.chat.id, _selectedTier, burnSeconds: _burnSec);
                            if (context.mounted) Navigator.pop(context);
                          },
                          style: ElevatedButton.styleFrom(
                            backgroundColor: _selectedTier.colorA,
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                          ),
                          icon: Icon(_selectedTier.icon, size: 18),
                          label: Text(ar ? 'تطبيق التشفير الآن' : 'Apply Encryption Tier'),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _benchRow(QBenchResult b, QGramPalette p) {
    return Container(
      margin: const EdgeInsets.only(bottom: 6),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
      decoration: BoxDecoration(
        color: p.bgInput.withValues(alpha: 0.7),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        children: [
          Icon(b.tier.icon, size: 15, color: b.tier.colorA),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              '${b.tier.shortLabel}${b.paddedSize > 0 ? ' (pad ${b.paddedSize}B)' : ''}',
              style: TextStyle(color: p.textPrimary, fontSize: 12, fontWeight: FontWeight.w600),
            ),
          ),
          Text(
            'enc ${b.encryptMicros}µs • dec ${b.decryptMicros}µs • +${b.wireOverheadBytes}B',
            style: TextStyle(fontFamily: 'monospace', fontSize: 11, color: p.textSecondary),
          ),
          const SizedBox(width: 8),
          Icon(
            b.verified ? Icons.verified_rounded : Icons.error_outline_rounded,
            size: 16,
            color: b.verified ? const Color(0xFF10B981) : p.danger,
          ),
        ],
      ),
    );
  }
}

/// Shows the exact raw cryptographic envelope for any message bubble.
void showEnvelopeInspector(BuildContext context, QMessage msg, QGramPalette p, bool ar) {
  final env = msg.envelope;
  showDialog(
    context: context,
    builder: (_) => AlertDialog(
      backgroundColor: p.bgSurface,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22), side: BorderSide(color: p.border)),
      title: Row(
        children: [
          Icon(msg.cryptoTier.icon, color: msg.cryptoTier.colorA),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              ar ? 'مفتش الغلاف المشفّر' : 'Envelope Inspector',
              style: TextStyle(color: p.textPrimary, fontWeight: FontWeight.w800, fontSize: 16),
            ),
          ),
        ],
      ),
      content: SizedBox(
        width: 460,
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              _kv('Algorithm', msg.cryptoTier.fullName(ar), p),
              _kv('Quantum Safe', msg.cryptoTier.isQuantumSafe ? 'YES (FIPS 203 ML-KEM)' : 'Classical only', p),
              if (env != null) ...[
                _kv('Key Fingerprint', env.fingerprint, p),
                _kv('Plaintext Size', '${env.plaintextSize} bytes', p),
                if (env.paddedSize > 0) _kv('Padded Bucket', '${env.paddedSize} bytes (traffic-analysis hidden)', p),
                _kv('Primary Nonce', env.nonce, p),
                if (env.outerNonce.isNotEmpty) _kv('Outer Cascade Nonce', env.outerNonce, p),
                if (env.ephemeralX25519.isNotEmpty) _kv('Ephemeral X25519', _trunc(env.ephemeralX25519), p),
                if (env.kemCiphertext.isNotEmpty) _kv('ML-KEM Ciphertext', '${_trunc(env.kemCiphertext)} (${env.kemCiphertext.length} b64 chars)', p),
                _kv('Ciphertext', _trunc(env.ciphertext), p),
              ] else
                Text(
                  ar
                      ? 'الرسالة في الوضع المحلي. شغّل Go Backend لعرض الغلاف الكامل المشفّر.'
                      : 'Running in local preview mode. Connect Go backend to inspect live wire ciphertext.',
                  style: TextStyle(color: p.textSecondary, fontSize: 12.5),
                ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: Text(ar ? 'إغلاق' : 'Close')),
      ],
    ),
  );
}

String _trunc(String s) => s.length > 48 ? '${s.substring(0, 48)}…' : s;

Widget _kv(String k, String v, QGramPalette p) => Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(k, style: TextStyle(color: p.accentSecondary, fontSize: 11, fontWeight: FontWeight.w700)),
          const SizedBox(height: 2),
          SelectableText(v, style: TextStyle(fontFamily: 'monospace', color: p.textPrimary, fontSize: 12)),
        ],
      ),
    );
