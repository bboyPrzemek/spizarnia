class PantryMember {
  const PantryMember({
    required this.uid,
    required this.email,
    required this.name,
    required this.role,
  });

  final String uid;
  final String email;
  final String name;

  /// 'owner' albo 'member'
  final String role;

  bool get isOwner => role == 'owner';
}

class Pantry {
  const Pantry({
    required this.id,
    required this.name,
    required this.ownerId,
    required this.members,
  });

  final String id;
  final String name;
  final String ownerId;
  final List<PantryMember> members;

  bool isOwner(String uid) => ownerId == uid;
}
