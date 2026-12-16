/// Child profile data model used by the child-agent UI.
///
/// Mirrors the `child` object from the reference `data.ts` in the
/// childapp-UI React repo.
class Child {
  const Child({
    required this.name,
    required this.avatarInitials,
    required this.age,
    required this.parentName,
    required this.connectionStatus,
    required this.deviceName,
    this.lastSync,
  });

  factory Child.fromJson(Map<String, dynamic> json) => Child(
        name: json['name'] as String,
        avatarInitials: json['avatarInitials'] as String,
        age: json['age'] as int,
        parentName: json['parentName'] as String,
        connectionStatus: json['connectionStatus'] as String,
        deviceName: json['deviceName'] as String,
        lastSync: json['lastSync'] as String?,
      );

  Map<String, dynamic> toJson() => <String, dynamic>{
        'name': name,
        'avatarInitials': avatarInitials,
        'age': age,
        'parentName': parentName,
        'connectionStatus': connectionStatus,
        'deviceName': deviceName,
        'lastSync': lastSync,
      };

  final String name;
  final String avatarInitials;
  final int age;
  final String parentName;
  final String connectionStatus;
  final String deviceName;
  final String? lastSync;
}