class SellerPaymentAccountModel {
  SellerPaymentAccountModel({
    required this.id,
    required this.bankName,
    required this.accountNumber,
    required this.accountHolder,
  });

  final String id;
  final String bankName;
  final String accountNumber;
  final String accountHolder;

  String get maskedAccountNumber {
    if (accountNumber.length <= 4) return accountNumber;
    return '•••• •••• ${accountNumber.substring(accountNumber.length - 4)}';
  }
}
