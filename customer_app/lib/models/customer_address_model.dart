class CustomerAddressModel {
  const CustomerAddressModel({
    required this.id,
    required this.label,
    required this.recipientName,
    required this.phoneNumber,
    required this.addressLine,
    this.city,
    this.district,
    this.deliveryNotes,
    this.isDefault = false,
  });

  final String id;
  final String label;
  final String recipientName;
  final String phoneNumber;
  final String addressLine;
  final String? city;
  final String? district;
  final String? deliveryNotes;
  final bool isDefault;

  String get formattedAddress {
    final parts = [
      addressLine,
      if (district != null && district!.isNotEmpty) district,
      if (city != null && city!.isNotEmpty) city,
    ];
    return parts.join(', ');
  }

  factory CustomerAddressModel.fromJson(Map<String, dynamic> json) {
    return CustomerAddressModel(
      id: (json['id'] ?? '').toString(),
      label: (json['label'] ?? 'Home').toString(),
      recipientName: (json['recipient_name'] ?? '').toString(),
      phoneNumber: (json['phone_number'] ?? '').toString(),
      addressLine: (json['address_line'] ?? '').toString(),
      city: json['city']?.toString(),
      district: json['district']?.toString(),
      deliveryNotes: json['delivery_notes']?.toString(),
      isDefault: json['is_default'] as bool? ?? false,
    );
  }
}

