class CommunityGroup {
  const CommunityGroup({
    required this.id,
    required this.name,
    required this.member,
  });
  final String id;
  final String name;
  final bool member;

  factory CommunityGroup.fromJson(Map<String, dynamic> json) => CommunityGroup(
    id: json['id'] as String,
    name: json['name'] as String,
    member: json['member'] as bool,
  );
}

class Friendship {
  const Friendship({
    required this.userId,
    required this.state,
    required this.incoming,
  });
  final String userId;
  final String state;
  final bool incoming;

  factory Friendship.fromJson(Map<String, dynamic> json) => Friendship(
    userId: json['userId'] as String,
    state: json['state'] as String,
    incoming: json['incoming'] as bool,
  );
}
