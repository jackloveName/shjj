import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../services/app_session.dart';
import '../services/protocol_service.dart';
import '../theme.dart';
import '../widgets/common.dart';
import '../widgets/protocol_content_sheet.dart';

abstract final class _LoginPalette {
  static const panelStart = Color(0xFF1E2E27);
  static const panelEnd = Color(0xFF16221C);
  static const panelEdge = Color(0xFF34473D);
  static const panelSpine = Color(0xFF40594C);
  static const panelSpineEdge = Color(0xFF5A7566);
  static const field = Color(0xFF18251F);
  static const fieldFocused = Color(0xFF1D2F27);
  static const fieldEdge = Color(0xFF304239);
  static const divider = Color(0xFF2A3932);
  static const heading = Color(0xFFF1EEE3);
  static const body = Color(0xFFA5B2AB);
  static const muted = Color(0xFF7F9188);
  static const accent = Color(0xFF6BC8AD);
}

typedef RequestCodeAction = Future<void> Function(String mobile);
typedef LoginAction = Future<LoginResult> Function({
  required String phone,
  required String code,
  required String password,
  required bool codeMode,
});

class SplashPage extends StatefulWidget {
  const SplashPage({super.key, required this.onLogin, required this.onGuest});

  final VoidCallback onLogin;
  final VoidCallback onGuest;

  @override
  State<SplashPage> createState() => _SplashPageState();
}

class _SplashPageState extends State<SplashPage>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _scale;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 6),
    )..repeat(reverse: true);
    _scale = Tween<double>(
      begin: .92,
      end: 1.08,
    ).animate(CurvedAnimation(parent: _controller, curve: Curves.easeInOut));
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final disableMotion = MediaQuery.disableAnimationsOf(context);
    return LedgerScaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(26, 0, 26, 22),
          child: Column(
            children: [
              Expanded(
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    Positioned(
                      top: 28,
                      child: AnimatedBuilder(
                        animation: _scale,
                        builder: (context, child) => Transform.scale(
                          scale: disableMotion ? 1 : _scale.value,
                          child: child,
                        ),
                        child: _WatercolorWash(color: context.jade),
                      ),
                    ),
                    Positioned(
                      top: 30,
                      child: _BreathingRings(
                        color: context.jade,
                        accent: context.cinnabar,
                      ),
                    ),
                    Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          width: 86,
                          height: 86,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: context.card.withValues(alpha: .8),
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: context.jade.withValues(alpha: .34),
                            ),
                            boxShadow: [
                              BoxShadow(
                                color: context.jade.withValues(alpha: .24),
                                blurRadius: 34,
                                offset: const Offset(0, 16),
                              ),
                            ],
                          ),
                          child: Container(
                            margin: const EdgeInsets.all(6),
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: context.jade.withValues(alpha: .25),
                                width: .8,
                              ),
                            ),
                            alignment: Alignment.center,
                            child: Text(
                              '拾',
                              style: AppTextStyles.serif(
                                fontSize: 36,
                                color: context.jade,
                                letterSpacing: 0,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 22),
                        Text(
                          '拾花借记',
                          style: AppTextStyles.serif(
                            fontSize: 35,
                            color: context.ink,
                            letterSpacing: .3,
                          ),
                        ),
                        const SizedBox(height: 13),
                        Text(
                          '借出去的，都记得回来',
                          style: AppTextStyles.sans(
                            fontSize: 12.5,
                            color: context.ink3,
                            letterSpacing: .22,
                          ),
                        ),
                        const SizedBox(height: 16),
                        Text(
                          '物品借还 · 金钱往来 · 人情分寸\n一件件记下来，不算糊涂账',
                          textAlign: TextAlign.center,
                          style: AppTextStyles.sans(
                            fontSize: 12.5,
                            color: context.ink3,
                            height: 1.95,
                            letterSpacing: .04,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              PrimaryButton(
                label: '手机号体验登录',
                icon: Icons.person_outline_rounded,
                onTap: widget.onLogin,
              ),
              const SizedBox(height: 14),
              TextButton(
                onPressed: widget.onGuest,
                style: TextButton.styleFrom(
                  foregroundColor: context.ink3,
                  minimumSize: const Size.fromHeight(44),
                ),
                child: Text.rich(
                  TextSpan(
                    text: '先随便逛逛 · ',
                    children: [
                      TextSpan(
                        text: '游客模式',
                        style: AppTextStyles.sans(
                          fontSize: 12,
                          color: context.jade,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                  style: AppTextStyles.sans(fontSize: 12, color: context.ink3),
                ),
              ),
              Text(
                '登录后账本自动保存\n游客最多借 3 次物品，数据保留 3 天',
                textAlign: TextAlign.center,
                style: AppTextStyles.sans(
                  fontSize: 10.5,
                  color: context.ink4,
                  height: 1.9,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _WatercolorWash extends StatelessWidget {
  const _WatercolorWash({required this.color});

  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 250,
      height: 250,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: RadialGradient(
          colors: [
            color.withValues(alpha: .18),
            color.withValues(alpha: .05),
            Colors.transparent,
          ],
          stops: const [0, .42, .72],
        ),
      ),
    );
  }
}

class _BreathingRings extends StatelessWidget {
  const _BreathingRings({required this.color, required this.accent});

  final Color color;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 196,
      height: 196,
      child: Stack(
        children: [_ring(0, color), _ring(22, color), _ring(44, accent)],
      ),
    );
  }

  Widget _ring(double inset, Color tint) {
    return Positioned(
      left: inset,
      right: inset,
      top: inset,
      bottom: inset,
      child: Container(
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          border: Border.all(color: tint.withValues(alpha: .14)),
        ),
      ),
    );
  }
}

class LoginPage extends StatefulWidget {
  const LoginPage({
    super.key,
    required this.onComplete,
    required this.onGuest,
    required this.onRequestCode,
    required this.onLogin,
    required this.loadProtocol,
  });

  final ValueChanged<LoginResult> onComplete;
  final VoidCallback onGuest;
  final RequestCodeAction onRequestCode;
  final LoginAction onLogin;
  final Future<String> Function(ProtocolKind kind) loadProtocol;

  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  bool _codeMode = false;
  bool _obscurePassword = true;
  bool _agreedToTerms = false;
  bool _submitting = false;
  bool _sendingCode = false;
  int _countdown = 0;
  Timer? _countdownTimer;
  final _phoneController = TextEditingController();
  final _passwordController = TextEditingController();
  final _codeController = TextEditingController();

  @override
  void dispose() {
    _countdownTimer?.cancel();
    _phoneController.dispose();
    _passwordController.dispose();
    _codeController.dispose();
    super.dispose();
  }

  Future<void> _sendCode() async {
    if (_countdown > 0 || _sendingCode) return;
    if (!_agreedToTerms) {
      showNotice(context, '请先阅读并同意隐私政策与平台注册协议');
      return;
    }
    final phone = _phoneController.text.replaceAll(RegExp(r'\D'), '');
    if (phone.length < 11) {
      showNotice(context, '请输入有效手机号');
      return;
    }
    FocusScope.of(context).unfocus();
    setState(() => _sendingCode = true);
    try {
      await widget.onRequestCode(phone);
    } on Object catch (error) {
      if (mounted) {
        setState(() => _sendingCode = false);
        showNotice(context, error.toString());
      }
      return;
    }
    if (!mounted) return;
    setState(() {
      _sendingCode = false;
      _countdown = 60;
    });
    _countdownTimer?.cancel();
    _countdownTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      setState(() {
        _countdown--;
        if (_countdown <= 0) timer.cancel();
      });
    });
    showNotice(context, '验证码已发送，请留意短信');
  }

  Future<void> _submitLogin() async {
    if (_submitting) return;
    if (!_agreedToTerms) {
      showNotice(context, '请先阅读并同意隐私政策与平台注册协议');
      return;
    }
    final phone = _phoneController.text.replaceAll(RegExp(r'\D'), '');
    if (phone.length < 11) {
      showNotice(context, '请输入有效手机号');
      return;
    }
    if (_codeMode) {
      if (_codeController.text.length != 6) {
        showNotice(context, '请输入 6 位验证码');
        return;
      }
    } else if (_passwordController.text.isEmpty) {
      showNotice(context, '请输入密码');
      return;
    }
    FocusScope.of(context).unfocus();
    setState(() => _submitting = true);
    try {
      final result = await widget.onLogin(
        phone: phone,
        code: _codeController.text.trim(),
        password: _passwordController.text,
        codeMode: _codeMode,
      );
      if (!mounted) return;
      widget.onComplete(result);
    } on Object catch (error) {
      if (mounted) {
        setState(() => _submitting = false);
        showNotice(context, error.toString());
      }
    }
  }

  Future<void> _showLegalDocument(BuildContext context, ProtocolKind kind) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: const Color(0xFF16211C),
      builder: (sheetContext) =>
          ProtocolContentSheet(kind: kind, loadProtocol: widget.loadProtocol),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Theme(
      data: AppTheme.dark,
      child: Builder(
        builder: (context) => AnnotatedRegion<SystemUiOverlayStyle>(
          value: SystemUiOverlayStyle.light,
          child: LedgerScaffold(
            backgroundColor: const Color(0xFF121F1A),
            body: Stack(
              children: [
                const Positioned.fill(child: _LoginBackdrop()),
                SafeArea(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(24, 14, 24, 20),
                    keyboardDismissBehavior:
                        ScrollViewKeyboardDismissBehavior.onDrag,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const SizedBox(height: 8),
                        Row(
                          children: [
                            Container(
                              width: 54,
                              height: 54,
                              padding: const EdgeInsets.all(4),
                              decoration: BoxDecoration(
                                color: const Color(0xFFF8F6ED),
                                borderRadius: BorderRadius.circular(16),
                                boxShadow: [
                                  BoxShadow(
                                    color: context.jade.withValues(alpha: .2),
                                    blurRadius: 25,
                                    offset: const Offset(0, 10),
                                  ),
                                ],
                              ),
                              child: ClipRRect(
                                borderRadius: BorderRadius.circular(12),
                                child: Image.asset(
                                  'assets/branding/app_icon_runtime.png',
                                  fit: BoxFit.cover,
                                ),
                              ),
                            ),
                            const SizedBox(width: 14),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    '拾花借记',
                                    style: AppTextStyles.serif(
                                      fontSize: 22,
                                      color: const Color(0xFFF0EDE2),
                                      letterSpacing: .12,
                                    ),
                                  ),
                                  const SizedBox(height: 3),
                                  Text(
                                    '拾物 · 借还 · 归架 · 随记随存',
                                    style: AppTextStyles.sans(
                                      fontSize: 10,
                                      color: const Color(0xFF8B9B94),
                                      letterSpacing: .06,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 20),
                        Text(
                          _codeMode ? '借一程，记一页。' : '拾一物，借一程，\n记一页。',
                          style: AppTextStyles.serif(
                            fontSize: 31,
                            color: const Color(0xFFF1EEE3),
                            height: 1.28,
                            letterSpacing: .045,
                          ),
                        ),
                        const SizedBox(height: 13),
                        Text(
                          _codeMode ? '用短信打开账页，接着上次继续记录。' : '花会重新开，借出的也都该回来。',
                          style: AppTextStyles.sans(
                            fontSize: 12,
                            color: const Color(0xFF8E9E96),
                            height: 1.75,
                          ),
                        ),
                        const SizedBox(height: 17),
                        Stack(
                          clipBehavior: Clip.none,
                          children: [
                            Positioned(
                              left: 7,
                              right: 0,
                              top: 7,
                              bottom: 0,
                              child: DecoratedBox(
                                decoration: BoxDecoration(
                                  color: _LoginPalette.panelSpine,
                                  borderRadius: BorderRadius.circular(24),
                                  border: Border.all(
                                    color: _LoginPalette.panelSpineEdge,
                                  ),
                                ),
                              ),
                            ),
                            Theme(
                              data: AppTheme.dark,
                              child: Container(
                                padding: const EdgeInsets.fromLTRB(
                                  14,
                                  14,
                                  14,
                                  14,
                                ),
                                decoration: BoxDecoration(
                                  gradient: const LinearGradient(
                                    begin: Alignment.topLeft,
                                    end: Alignment.bottomRight,
                                    colors: [
                                      _LoginPalette.panelStart,
                                      _LoginPalette.panelEnd,
                                    ],
                                  ),
                                  borderRadius: BorderRadius.circular(24),
                                  border: Border.all(
                                    color: _LoginPalette.panelEdge,
                                  ),
                                  boxShadow: [
                                    BoxShadow(
                                      color: _LoginPalette.accent.withValues(
                                        alpha: .09,
                                      ),
                                      blurRadius: 58,
                                      spreadRadius: 3,
                                    ),
                                    BoxShadow(
                                      color: Colors.black.withValues(
                                        alpha: .34,
                                      ),
                                      blurRadius: 34,
                                      offset: const Offset(0, 18),
                                    ),
                                  ],
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      children: [
                                        Container(
                                          width: 32,
                                          height: 35,
                                          alignment: Alignment.center,
                                          decoration: BoxDecoration(
                                            color: const Color(0xFFFAF6EA),
                                            borderRadius: BorderRadius.circular(
                                              6,
                                            ),
                                            border: Border.all(
                                              color: const Color(0xFFC45642)
                                                  .withValues(alpha: .45),
                                            ),
                                          ),
                                          child: Text(
                                            '记',
                                            style: AppTextStyles.serif(
                                              fontSize: 16,
                                              color: const Color(0xFFB84A36),
                                              letterSpacing: 0,
                                            ),
                                          ),
                                        ),
                                        const SizedBox(width: 10),
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                              Text(
                                                '翻开账页',
                                                style: AppTextStyles.serif(
                                                  fontSize: 17,
                                                  color: _LoginPalette.heading,
                                                  letterSpacing: .08,
                                                ),
                                              ),
                                              const SizedBox(height: 2),
                                              Text(
                                                '登录后，往来自动保存',
                                                style: AppTextStyles.sans(
                                                  fontSize: 9.5,
                                                  color: _LoginPalette.muted,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                        Text(
                                          '第 01 页',
                                          style: AppTextStyles.serif(
                                            fontSize: 8.5,
                                            color: _LoginPalette.muted,
                                            letterSpacing: .1,
                                          ),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 11),
                                    _SegmentedTabs(
                                      value: _codeMode ? 1 : 0,
                                      labels: const ['密码登录', '验证码登录'],
                                      onChanged: (value) {
                                        FocusScope.of(context).unfocus();
                                        setState(() => _codeMode = value == 1);
                                      },
                                    ),
                                    const SizedBox(height: 12),
                                    _LoginTextField(
                                      label: '手机号',
                                      controller: _phoneController,
                                      hintText: '请输入手机号',
                                      icon: Icons.phone_iphone_rounded,
                                      keyboardType: TextInputType.phone,
                                      textInputAction: TextInputAction.next,
                                    ),
                                    const SizedBox(height: 8),
                                    AnimatedSize(
                                      duration: const Duration(
                                        milliseconds: 220,
                                      ),
                                      curve: Curves.easeOutCubic,
                                      alignment: Alignment.topCenter,
                                      child: _codeMode
                                          ? _LoginTextField(
                                              key: const ValueKey('code-field'),
                                              label: '验证码',
                                              controller: _codeController,
                                              hintText: '6 位数字验证码',
                                              icon: Icons.shield_outlined,
                                              keyboardType:
                                                  TextInputType.number,
                                              textInputAction:
                                                  TextInputAction.done,
                                              maxLength: 6,
                                              letterSpacing: 2.5,
                                              inputFormatters: [
                                                FilteringTextInputFormatter
                                                    .digitsOnly,
                                                LengthLimitingTextInputFormatter(
                                                  6,
                                                ),
                                              ],
                                              onSubmitted: (_) =>
                                                  _submitLogin(),
                                              trailing: TextButton(
                                                onPressed: _sendCode,
                                                style: TextButton.styleFrom(
                                                  foregroundColor:
                                                      _LoginPalette.accent,
                                                  minimumSize: const Size(
                                                    74,
                                                    40,
                                                  ),
                                                  padding:
                                                      const EdgeInsets.symmetric(
                                                        horizontal: 4,
                                                      ),
                                                  textStyle: AppTextStyles.sans(
                                                    fontSize: 11.5,
                                                    fontWeight: FontWeight.w600,
                                                  ),
                                                ),
                                                child: Text(
                                                  _countdown > 0
                                                      ? '${_countdown}s 后重发'
                                                      : _sendingCode
                                                      ? '发送中…'
                                                      : '获取验证码',
                                                ),
                                              ),
                                            )
                                          : _LoginTextField(
                                              key: const ValueKey(
                                                'password-field',
                                              ),
                                              label: '密码',
                                              controller: _passwordController,
                                              hintText: '请输入登录密码',
                                              icon: Icons.lock_outline_rounded,
                                              obscureText: _obscurePassword,
                                              textInputAction:
                                                  TextInputAction.done,
                                              onSubmitted: (_) =>
                                                  _submitLogin(),
                                              trailing: IconButton(
                                                tooltip: _obscurePassword
                                                    ? '显示密码'
                                                    : '隐藏密码',
                                                onPressed: () => setState(
                                                  () => _obscurePassword =
                                                      !_obscurePassword,
                                                ),
                                                icon: Icon(
                                                  _obscurePassword
                                                      ? Icons
                                                            .visibility_outlined
                                                      : Icons
                                                            .visibility_off_outlined,
                                                  size: 19,
                                                  color: _LoginPalette.muted,
                                                ),
                                              ),
                                            ),
                                    ),
                                    const SizedBox(height: 12),
                                    Row(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.center,
                                      children: [
                                        InkWell(
                                          key: const ValueKey('terms-checkbox'),
                                          onTap: () => setState(
                                            () => _agreedToTerms =
                                                !_agreedToTerms,
                                          ),
                                          borderRadius: BorderRadius.circular(
                                            5,
                                          ),
                                          child: AnimatedContainer(
                                            duration: const Duration(
                                              milliseconds: 160,
                                            ),
                                            width: 18,
                                            height: 18,
                                            decoration: BoxDecoration(
                                              color: _agreedToTerms
                                                  ? AppColors.jade
                                                  : Colors.transparent,
                                              borderRadius:
                                                  BorderRadius.circular(5),
                                              border: Border.all(
                                                color: _agreedToTerms
                                                    ? AppColors.jade
                                                    : _LoginPalette.fieldEdge,
                                              ),
                                            ),
                                            child: _agreedToTerms
                                                ? const Icon(
                                                    Icons.check_rounded,
                                                    size: 13,
                                                    color: AppColors.paper2,
                                                  )
                                                : null,
                                          ),
                                        ),
                                        const SizedBox(width: 8),
                                        Expanded(
                                          child: Wrap(
                                            crossAxisAlignment:
                                                WrapCrossAlignment.center,
                                            spacing: 2,
                                            runSpacing: 2,
                                            children: [
                                              Text(
                                                '我已阅读并同意',
                                                style: AppTextStyles.sans(
                                                  fontSize: 10.8,
                                                  color: _LoginPalette.body,
                                                ),
                                              ),
                                              GestureDetector(
                                                onTap: () => _showLegalDocument(
                                                  context,
                                                  ProtocolKind.privacy,
                                                ),
                                                child: Text(
                                                  '《隐私政策》',
                                                  style: AppTextStyles.sans(
                                                    fontSize: 10.8,
                                                    color: _LoginPalette.accent,
                                                  ),
                                                ),
                                              ),
                                              Text(
                                                '与',
                                                style: AppTextStyles.sans(
                                                  fontSize: 10.8,
                                                  color: _LoginPalette.body,
                                                ),
                                              ),
                                              GestureDetector(
                                                onTap: () => _showLegalDocument(
                                                  context,
                                                  ProtocolKind.registration,
                                                ),
                                                child: Text(
                                                  '《平台注册协议》',
                                                  style: AppTextStyles.sans(
                                                    fontSize: 10.8,
                                                    color: _LoginPalette.accent,
                                                  ),
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 14),
                                    _NightPrimaryButton(
                                      label: _submitting ? '登录中…' : '登录',
                                      enabled: _agreedToTerms && !_submitting,
                                      onTap: _submitLogin,
                                    ),
                                    const SizedBox(height: 10),
                                    const Divider(
                                      height: 1,
                                      color: _LoginPalette.divider,
                                    ),
                                    const SizedBox(height: 8),
                                    Material(
                                      color: _LoginPalette.field,
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(13),
                                        side: const BorderSide(
                                          color: _LoginPalette.fieldEdge,
                                        ),
                                      ),
                                      child: InkWell(
                                        key: const ValueKey('guest-entry'),
                                        onTap: widget.onGuest,
                                        borderRadius: BorderRadius.circular(13),
                                        child: SizedBox(
                                          height: 46,
                                          child: Padding(
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 10,
                                            ),
                                            child: Row(
                                              children: [
                                                Container(
                                                  width: 28,
                                                  height: 28,
                                                  alignment: Alignment.center,
                                                  decoration: BoxDecoration(
                                                    color: _LoginPalette.accent
                                                        .withValues(alpha: .12),
                                                    borderRadius:
                                                        BorderRadius.circular(
                                                          8,
                                                        ),
                                                  ),
                                                  child: Text(
                                                    '游',
                                                    style: AppTextStyles.serif(
                                                      fontSize: 12,
                                                      color:
                                                          _LoginPalette.accent,
                                                      letterSpacing: 0,
                                                    ),
                                                  ),
                                                ),
                                                const SizedBox(width: 9),
                                                Expanded(
                                                  child: Column(
                                                    mainAxisAlignment:
                                                        MainAxisAlignment
                                                            .center,
                                                    crossAxisAlignment:
                                                        CrossAxisAlignment
                                                            .start,
                                                    children: [
                                                      Text(
                                                        '先以游客身份进入',
                                                        style:
                                                            AppTextStyles.sans(
                                                              fontSize: 11.5,
                                                              fontWeight:
                                                                  FontWeight
                                                                      .w600,
                                                              color:
                                                                  _LoginPalette
                                                                      .heading,
                                                            ),
                                                      ),
                                                      const SizedBox(height: 1),
                                                      Text(
                                                        '3 次借物 · 保留 3 天',
                                                        style:
                                                            AppTextStyles.sans(
                                                              fontSize: 8.8,
                                                              color:
                                                                  _LoginPalette
                                                                      .muted,
                                                            ),
                                                      ),
                                                    ],
                                                  ),
                                                ),
                                                Icon(
                                                  Icons.chevron_right_rounded,
                                                  size: 17,
                                                  color: _LoginPalette.muted,
                                                ),
                                              ],
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _NightPrimaryButton extends StatelessWidget {
  const _NightPrimaryButton({
    required this.label,
    required this.onTap,
    this.enabled = true,
  });

  final String label;
  final VoidCallback onTap;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      enabled: enabled,
      label: label,
      child: SizedBox(
        height: 50,
        width: double.infinity,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          decoration: BoxDecoration(
            gradient: enabled
                ? const LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [AppColors.jade, AppColors.jade2],
                  )
                : const LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [Color(0xFF20342B), Color(0xFF192A22)],
                  ),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: enabled
                  ? Colors.transparent
                  : _LoginPalette.accent.withValues(alpha: .22),
            ),
            boxShadow: [
              BoxShadow(
                color: AppColors.jade.withValues(alpha: enabled ? .2 : .07),
                blurRadius: enabled ? 22 : 12,
                offset: const Offset(0, 8),
              ),
            ],
          ),
          child: Material(
            color: Colors.transparent,
            borderRadius: BorderRadius.circular(14),
            child: InkWell(
              onTap: enabled ? onTap : null,
              borderRadius: BorderRadius.circular(14),
              child: Center(
                child: Text(
                  label,
                  style: AppTextStyles.sans(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: enabled ? AppColors.paper2 : _LoginPalette.muted,
                    letterSpacing: .06,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _SegmentedTabs extends StatelessWidget {
  const _SegmentedTabs({
    required this.value,
    required this.labels,
    required this.onChanged,
  });

  final int value;
  final List<String> labels;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 45,
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: _LoginPalette.field,
        borderRadius: BorderRadius.circular(13),
        border: Border.all(color: _LoginPalette.fieldEdge),
      ),
      child: Row(
        children: List.generate(labels.length, (index) {
          final selected = index == value;
          return Expanded(
            child: GestureDetector(
              onTap: () => onChanged(index),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 180),
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: selected
                      ? _LoginPalette.fieldFocused
                      : Colors.transparent,
                  borderRadius: BorderRadius.circular(10),
                  border: selected
                      ? Border.all(
                          color: _LoginPalette.accent.withValues(alpha: .42),
                        )
                      : null,
                ),
                child: Text(
                  labels[index],
                  style: AppTextStyles.sans(
                    fontSize: 12,
                    fontWeight: selected ? FontWeight.w700 : FontWeight.w400,
                    color: selected ? _LoginPalette.accent : _LoginPalette.body,
                  ),
                ),
              ),
            ),
          );
        }),
      ),
    );
  }
}

class _LoginTextField extends StatefulWidget {
  const _LoginTextField({
    super.key,
    required this.label,
    required this.controller,
    required this.hintText,
    required this.icon,
    this.trailing,
    this.keyboardType,
    this.textInputAction,
    this.obscureText = false,
    this.maxLength,
    this.inputFormatters,
    this.letterSpacing,
    this.onSubmitted,
  });

  final String label;
  final TextEditingController controller;
  final String hintText;
  final IconData icon;
  final Widget? trailing;
  final TextInputType? keyboardType;
  final TextInputAction? textInputAction;
  final bool obscureText;
  final int? maxLength;
  final List<TextInputFormatter>? inputFormatters;
  final double? letterSpacing;
  final ValueChanged<String>? onSubmitted;

  @override
  State<_LoginTextField> createState() => _LoginTextFieldState();
}

class _LoginTextFieldState extends State<_LoginTextField> {
  final _focusNode = FocusNode();

  @override
  void initState() {
    super.initState();
    _focusNode.addListener(_handleFocusChanged);
  }

  @override
  void dispose() {
    _focusNode
      ..removeListener(_handleFocusChanged)
      ..dispose();
    super.dispose();
  }

  void _handleFocusChanged() => setState(() {});

  @override
  Widget build(BuildContext context) {
    final focused = _focusNode.hasFocus;
    return Semantics(
      label: widget.label,
      textField: true,
      child: GestureDetector(
        onTap: _focusNode.requestFocus,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          height: 50,
          padding: const EdgeInsets.symmetric(horizontal: 13),
          decoration: BoxDecoration(
            color: focused ? _LoginPalette.fieldFocused : _LoginPalette.field,
            borderRadius: BorderRadius.circular(13),
            border: Border.all(
              color: focused ? _LoginPalette.accent : _LoginPalette.fieldEdge,
              width: focused ? 1.4 : 1,
            ),
            boxShadow: focused
                ? [
                    BoxShadow(
                      color: _LoginPalette.accent.withValues(alpha: .08),
                      blurRadius: 14,
                      spreadRadius: 1,
                    ),
                  ]
                : null,
          ),
          child: Row(
            children: [
              Icon(
                widget.icon,
                size: 17,
                color: focused ? _LoginPalette.accent : _LoginPalette.muted,
              ),
              const SizedBox(width: 11),
              Expanded(
                child: TextField(
                  controller: widget.controller,
                  focusNode: _focusNode,
                  keyboardType: widget.keyboardType,
                  textInputAction: widget.textInputAction,
                  obscureText: widget.obscureText,
                  maxLength: widget.maxLength,
                  inputFormatters: widget.inputFormatters,
                  onSubmitted: widget.onSubmitted,
                  cursorColor: _LoginPalette.accent,
                  style: AppTextStyles.sans(
                    fontSize: 14,
                    color: _LoginPalette.heading,
                    letterSpacing: widget.letterSpacing ?? .02,
                  ),
                  decoration: InputDecoration(
                    hintText: widget.hintText,
                    filled: false,
                    counterText: '',
                    isDense: true,
                    contentPadding: EdgeInsets.zero,
                    border: InputBorder.none,
                    enabledBorder: InputBorder.none,
                    focusedBorder: InputBorder.none,
                    disabledBorder: InputBorder.none,
                    errorBorder: InputBorder.none,
                    focusedErrorBorder: InputBorder.none,
                    hintStyle: AppTextStyles.sans(
                      fontSize: 11.5,
                      color: _LoginPalette.muted,
                    ),
                  ),
                ),
              ),
              if (widget.trailing != null) ...[
                const SizedBox(width: 5),
                widget.trailing!,
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _LoginBackdrop extends StatelessWidget {
  const _LoginBackdrop();

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: ClipRect(
        child: Stack(
          children: [
            Positioned.fill(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [
                      const Color(0xFF101B16),
                      const Color(0xFF151F1B),
                      const Color(0xFF0F1814),
                    ],
                  ),
                ),
              ),
            ),
            Positioned(
              top: -105,
              right: -74,
              child: _SoftOrb(
                size: 310,
                color: const Color(0xFF55B948),
                opacity: .24,
              ),
            ),
            Positioned(
              top: 145,
              right: -58,
              child: Transform.rotate(
                angle: -.12,
                child: Icon(
                  Icons.local_florist_outlined,
                  size: 230,
                  color: const Color(0xFF9ECAB8).withValues(alpha: .055),
                ),
              ),
            ),
            Positioned(
              bottom: 40,
              left: -130,
              child: _SoftOrb(
                size: 300,
                color: const Color(0xFF10AADD),
                opacity: .19,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SoftOrb extends StatelessWidget {
  const _SoftOrb({
    required this.size,
    required this.color,
    required this.opacity,
  });

  final double size;
  final Color color;
  final double opacity;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: RadialGradient(
          colors: [
            color.withValues(alpha: opacity),
            color.withValues(alpha: opacity * .42),
            Colors.transparent,
          ],
          stops: const [0, .56, .82],
        ),
      ),
    );
  }
}
