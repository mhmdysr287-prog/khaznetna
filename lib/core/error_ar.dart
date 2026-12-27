String formatArabicError(Object error) {
  final raw = error.toString().toLowerCase();
  if (raw.contains('invalid login credentials')) {
    return 'البريد الإلكتروني أو كلمة المرور غير صحيحة. لو أول مرة تستخدم التطبيق اضغط "اعمل حسابك".';
  }
  if (raw.contains('user already registered')) {
    return 'الحساب ده مسجّل بالفعل — اضغط على دخول للخزنة.';
  }
  if (raw.contains('password should be at least')) {
    return 'كلمة المرور لازم تكون 6 حروف أو أرقام على الأقل.';
  }
  if (raw.contains('email not confirmed')) {
    return 'الحساب محتاج تفعيل الإيميل (اقفل Confirm email في Supabase).';
  }
  if (raw.contains('socketexception') || raw.contains('network')) {
    return 'يبدو إن مفيش اتصال بالإنترنت حالياً — حاول تاني لما يرجع النت.';
  }
  return error
      .toString()
      .replaceAll('PostgrestException(message: ', '')
      .replaceAll('AuthException(message: ', '')
      .replaceAll('Exception: ', '');
}
