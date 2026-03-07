import 'package:flutter/material.dart';
import '../theme/app_colors.dart';

class CustomButton extends StatelessWidget {
  final VoidCallback onPressed;
  final Widget child;
  final bool isPrimary;
  final bool isLoading;
  final double? width;
  final EdgeInsetsGeometry? padding;

  const CustomButton({
    Key? key,
    required this.onPressed,
    required this.child,
    this.isPrimary = true,
    this.isLoading = false,
    this.width,
    this.padding,
  }) : super(key: key);

  @override
  Widget build(BuildContext context) {
    final backgroundColor =
        isPrimary ? AppColors.primaryBase : AppColors.surface;
    final foregroundColor =
        isPrimary ? Colors.white : AppColors.textPrimary;
    final borderColor = isPrimary ? Colors.transparent : AppColors.border;

    return Container(
      width: width,
      decoration: BoxDecoration(
        color: backgroundColor,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: borderColor),
        boxShadow: isPrimary
            ? [
                BoxShadow(
                  color: AppColors.primaryGlow,
                  blurRadius: 14,
                  offset: const Offset(0, 4),
                )
              ]
            : [],
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(8),
          onTap: isLoading ? null : onPressed,
          child: Padding(
            padding: padding ??
                const EdgeInsets.symmetric(horizontal: 24.0, vertical: 12.0),
            child: Center(
              child: isLoading
                  ? SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        valueColor: AlwaysStoppedAnimation<Color>(foregroundColor),
                      ),
                    )
                  : DefaultTextStyle(
                      style: TextStyle(
                        fontFamily: 'Outfit',
                        color: foregroundColor,
                        fontWeight: FontWeight.w600,
                        fontSize: 16,
                      ),
                      child: child,
                    ),
            ),
          ),
        ),
      ),
    );
  }
}
