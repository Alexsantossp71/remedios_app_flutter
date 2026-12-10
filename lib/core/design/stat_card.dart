import 'package:material_ui/material_ui.dart';

import 'brand_colors.dart';

/// Cartão de estatística do painel — equivalente do `.app-stat-card` do
/// PWA: superfície com gradiente sutil, borda fina, sombra suave e o
/// `.stat-icon` em caixa arredondada com anel interno.
class StatCard extends StatelessWidget {
  const StatCard({
    super.key,
    required this.icon,
    required this.value,
    required this.label,
    this.iconColor,
  });

  final IconData icon;
  final String value;
  final String label;

  /// Cor do acento do ícone; o padrão é o teal de ação da marca.
  final Color? iconColor;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final accent = iconColor ?? BrandColors.teal700;
    final valueColor = isDark ? BrandColors.darkInk : BrandColors.ink;
    // Design audit: escurecer labelColor para WCAG AA (≥4.5:1 contraste).
    // Antes: BrandColors.muted (#7A8A99 ≈ 3:1 sobre branco). Agora: #5A6A79
    // (≈ 5.5:1 sobre branco).
    final labelColor = isDark ? BrandColors.darkMuted : const Color(0xFF5A6A79);

    // Design audit: em telas estreitas (3 colunas no "Hoje") o card não
    // cabe com o espaçamento de desktop — labels como "consultas no dia"
    // eram cortados no meio da palavra. Compacto reduz padding, ícone e
    // fonte sem perder legibilidade. A decisão usa a largura da janela via
    // MediaQuery e não um LayoutBuilder: StatCards vivem dentro de
    // IntrinsicHeight em algumas telas, e LayoutBuilder não responde a
    // consultas de altura intrínseca (quebra o layout).
    final compact = MediaQuery.sizeOf(context).width < 380;
    final double pad = compact ? 12 : 20;
    final double iconBox = compact ? 34 : 40;
    final double iconSize = compact ? 19 : 22;
    final double valueSize = compact ? 17 : 20;
    final double labelSize = compact ? 11 : 12.5;

    return Container(
      padding: EdgeInsets.all(pad),
      decoration: BoxDecoration(
        // linear-gradient(145deg, #fff, #fbfefe) — e no escuro #1e293b → #192a32.
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: isDark
              ? const [BrandColors.darkSurface, Color(0xFF192A32)]
              : const [Colors.white, Color(0xFFFBFEFE)],
        ),
        borderRadius: BorderRadius.circular(compact ? 16 : 20),
        border: Border.all(
          color: isDark ? BrandColors.darkLine : BrandColors.line,
        ),
        boxShadow: [
          BoxShadow(
            color: isDark
                ? Colors.black.withValues(alpha: .14)
                : BrandColors.shadowSoft.withValues(alpha: .35),
            offset: const Offset(0, 8),
            blurRadius: 28,
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: iconBox,
            height: iconBox,
            decoration: BoxDecoration(
              color: accent.withValues(alpha: isDark ? .18 : .10),
              borderRadius: BorderRadius.circular(compact ? 12 : 14),
              border: Border.all(color: accent.withValues(alpha: .07)),
            ),
            child: Icon(icon, size: iconSize, color: accent),
          ),
          SizedBox(height: compact ? 8 : 10),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: valueSize,
              height: 1.2,
              fontWeight: FontWeight.w800,
              color: valueColor,
            ),
          ),
          const SizedBox(height: 2),
          // Palavra única maior que o card (ex.: "Agendados" em 3 colunas
          // a 390px) quebrava no meio ("Agendado/s") — a quebra de palavra
          // é o fallback do wrap quando a palavra excede a linha. Palavra
          // única escala para caber; frase continua com quebra em 2 linhas.
          label.contains(' ')
              ? Text(
                  label,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: labelSize,
                    height: 1.2,
                    color: labelColor,
                  ),
                )
              : FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    label,
                    maxLines: 1,
                    softWrap: false,
                    style: TextStyle(
                      fontSize: labelSize,
                      height: 1.2,
                      color: labelColor,
                    ),
                  ),
                ),
        ],
      ),
    );
  }
}
