/// Presents legacy payment wording without changing immutable posted journals.
String financialMemoDisplay(String memo) {
  if (memo.startsWith('Receipt received from ')) {
    return 'Payment received from ${memo.substring('Receipt received from '.length)}';
  }
  if (memo.startsWith('Receipt into ')) {
    return 'Payment received into ${memo.substring('Receipt into '.length)}';
  }
  return memo;
}
