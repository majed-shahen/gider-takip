/// Above this an amount is probably a typo or a misread (an extra zero, a
/// date read as the total): ₺20.000.
const largeAmountKurus = 2000000;

/// More than ₺20.000 ([largeAmountKurus]): ask "Tutarı kontrol et" before
/// saving. A warning only; the user can still save it.
bool isLargeAmount(int kurus) => kurus > largeAmountKurus;
