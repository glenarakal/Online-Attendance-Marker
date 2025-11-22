class ShopInfo {
  String name;
  String address;
  String contact;
  ShopInfo({this.name = '', this.address = '', this.contact = ''});
}

class BillItem {
  String name;
  int qty;
  double rate;
  double get amount => qty * rate;
  BillItem({required this.name, required this.qty, required this.rate});
}