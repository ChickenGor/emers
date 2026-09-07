import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../models/aed_report.dart';
import '../services/firestore_service.dart';
import '../widgets/common_widgets.dart';
import 'report_aed_page.dart';

class CommunityHubPage extends StatelessWidget {
  const CommunityHubPage({super.key});

  @override
  Widget build(BuildContext context) {
    final bool isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      backgroundColor: isDark ? const Color(0xFF121214) : const Color(0xFFF7F8FA),
      body: Column(
        children: [
          // Top Navigation Bar
          StandardTopBar(
            child: Row(
              children: [
                GestureDetector(
                  onTap: () => Navigator.pop(context),
                  child: Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: isDark ? Colors.white.withValues(alpha: 0.08) : Colors.black.withValues(alpha: 0.04),
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      Icons.arrow_back_ios_new_rounded,
                      size: 18,
                      color: isDark ? Colors.white : Colors.black87,
                    ),
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(7),
                        decoration: BoxDecoration(
                          color: Colors.red.withValues(alpha: 0.12),
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(Icons.hub_rounded, color: Colors.red, size: 20),
                      ),
                      const SizedBox(width: 10),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            "Community Hub",
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w900,
                              color: isDark ? Colors.white : const Color(0xFF1B1C20),
                            ),
                          ),
                          Text(
                            "AED network & lifesaving ranks",
                            style: TextStyle(
                              fontSize: 11,
                              color: isDark ? Colors.grey[400] : Colors.grey[600],
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),

          // Main Scrollable Body
          Expanded(
            child: StreamBuilder<List<AEDReport>>(
              stream: FirestoreService().getApprovedAEDs(),
              builder: (context, aedSnapshot) {
                final aeds = aedSnapshot.data ?? [];
                final isLoading = aedSnapshot.connectionState == ConnectionState.waiting && aeds.isEmpty;

                return SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(20, 16, 20, 40),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // 1. Global Impact Card
                      _buildGlobalImpactCard(aeds, isLoading, isDark),
                      const SizedBox(height: 28),

                      // 2. Latest Updates Section (Time-bucketed addition counts)
                      _buildSectionHeader(
                        title: "LATEST UPDATES",
                        icon: Icons.update_rounded,
                        isDark: isDark,
                      ),
                      const SizedBox(height: 12),
                      _buildLatestUpdatesCard(aeds, isDark),
                      const SizedBox(height: 28),

                      // 3. AEDs By State
                      _buildSectionHeader(
                        title: "AEDS BY STATE",
                        icon: Icons.map_rounded,
                        isDark: isDark,
                      ),
                      const SizedBox(height: 12),
                      _StateDistributionCard(aeds: aeds, isDark: isDark),
                      const SizedBox(height: 28),

                      // 4. Top Contributors Leaderboard (Usernames only)
                      _buildSectionHeader(
                        title: "TOP CONTRIBUTORS",
                        icon: Icons.emoji_events_rounded,
                        isDark: isDark,
                      ),
                      const SizedBox(height: 12),
                      _buildLeaderboardSection(isDark),
                      const SizedBox(height: 28),

                      // 4. Contribute CTA Banner
                      _buildContributeBanner(context, isDark),
                    ],
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  // --- SECTION HEADER ---
  Widget _buildSectionHeader({required String title, required IconData icon, required bool isDark}) {
    return Row(
      children: [
        Icon(icon, size: 16, color: Colors.red),
        const SizedBox(width: 8),
        Text(
          title,
          style: const TextStyle(
            fontWeight: FontWeight.w900,
            fontSize: 12,
            color: Colors.red,
            letterSpacing: 1.1,
          ),
        ),
      ],
    );
  }

  // --- 1. GLOBAL IMPACT CARD ---
  Widget _buildGlobalImpactCard(List<AEDReport> aeds, bool isLoading, bool isDark) {
    final verifiedCount = aeds.where((a) => a.isVerified).length;
    final communityCount = aeds.where((a) => a.source != 'google').length;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFFE53935), Color(0xFFB71C1C)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(24),
        boxShadow: [
          BoxShadow(
            color: Colors.red.withValues(alpha: 0.35),
            blurRadius: 18,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                "MALAYSIA AED REGISTRY",
                style: TextStyle(
                  color: Colors.white70,
                  fontSize: 10.5,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 1.2,
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.2),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.shield_rounded, size: 12, color: Colors.white),
                    SizedBox(width: 4),
                    Text(
                      "LIVE",
                      style: TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.w900),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                isLoading ? "..." : "${aeds.length}",
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 44,
                  fontWeight: FontWeight.w900,
                  height: 1.0,
                ),
              ),
              const SizedBox(width: 10),
              const Padding(
                padding: EdgeInsets.only(bottom: 6),
                child: Text(
                  "AEDs Registered",
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 14,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(
              color: Colors.black.withValues(alpha: 0.15),
              borderRadius: BorderRadius.circular(16),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Row(
                    children: [
                      const Icon(Icons.verified_rounded, size: 16, color: Colors.white70),
                      const SizedBox(width: 6),
                      Text(
                        "$verifiedCount Verified",
                        style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w600),
                      ),
                    ],
                  ),
                ),
                Container(height: 16, width: 1, color: Colors.white24),
                const SizedBox(width: 14),
                Expanded(
                  child: Row(
                    children: [
                      const Icon(Icons.people_alt_rounded, size: 16, color: Colors.white70),
                      const SizedBox(width: 6),
                      Text(
                        "$communityCount Community",
                        style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w600),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // --- 2. LATEST UPDATES (TIME-BUCKETED AED ADDITIONS) ---
  Widget _buildLatestUpdatesCard(List<AEDReport> aeds, bool isDark) {
    final now = DateTime.now();

    // Sort AEDs descending by creation/timestamp
    final sortedAeds = aeds.toList()..sort((a, b) => b.timestamp.compareTo(a.timestamp));

    // 1. Past few hours (within last 24 hours)
    final pastHoursAeds = sortedAeds.where((a) {
      final diff = now.difference(a.timestamp);
      return diff.inHours < 24 && !diff.isNegative;
    }).toList();

    // 2. Past few days (within last 7 days)
    final pastDaysAeds = sortedAeds.where((a) {
      final diff = now.difference(a.timestamp);
      return diff.inDays < 7 && !diff.isNegative;
    }).toList();

    // 3. This month (same year & month)
    final thisMonthAeds = sortedAeds.where((a) {
      return a.timestamp.year == now.year && a.timestamp.month == now.month;
    }).toList();

    // 4. Past few months (within last 180 days)
    final pastMonthsAeds = sortedAeds.where((a) {
      final diff = now.difference(a.timestamp);
      return diff.inDays <= 180 && !diff.isNegative;
    }).toList();

    // Determine cascade selection:
    String headline;
    String timeframeBadge;
    Color badgeColor;
    IconData statusIcon;
    List<AEDReport> displayAeds = [];

    if (pastHoursAeds.isNotEmpty) {
      final count = pastHoursAeds.length;
      headline = "$count ${count == 1 ? 'AED' : 'AEDs'} added in the past few hours";
      timeframeBadge = "PAST FEW HOURS";
      badgeColor = const Color(0xFF007AFF);
      statusIcon = Icons.bolt_rounded;
      displayAeds = pastHoursAeds;
    } else if (pastDaysAeds.isNotEmpty) {
      final count = pastDaysAeds.length;
      headline = "$count ${count == 1 ? 'AED' : 'AEDs'} added in the past few days";
      timeframeBadge = "PAST FEW DAYS";
      badgeColor = const Color(0xFF34C759);
      statusIcon = Icons.calendar_today_rounded;
      displayAeds = pastDaysAeds;
    } else if (thisMonthAeds.isNotEmpty) {
      final count = thisMonthAeds.length;
      headline = "$count ${count == 1 ? 'AED' : 'AEDs'} added this month";
      timeframeBadge = "THIS MONTH";
      badgeColor = const Color(0xFFFF9500);
      statusIcon = Icons.date_range_rounded;
      displayAeds = thisMonthAeds;
    } else if (pastMonthsAeds.isNotEmpty) {
      final count = pastMonthsAeds.length;
      headline = "$count ${count == 1 ? 'AED' : 'AEDs'} added in the past few months";
      timeframeBadge = "PAST FEW MONTHS";
      badgeColor = const Color(0xFFAF52DE);
      statusIcon = Icons.history_rounded;
      displayAeds = pastMonthsAeds;
    } else {
      headline = "No new AEDs added recently";
      timeframeBadge = "ALL CAUGHT UP";
      badgeColor = Colors.grey;
      statusIcon = Icons.check_circle_outline_rounded;
      displayAeds = [];
    }

    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF1E1F24) : Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: isDark ? Colors.white12 : Colors.black.withValues(alpha: 0.06),
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.05),
            blurRadius: 12,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header banner
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 14),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: badgeColor.withValues(alpha: 0.12),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(statusIcon, color: badgeColor, size: 20),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                        decoration: BoxDecoration(
                          color: badgeColor.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          timeframeBadge,
                          style: TextStyle(
                            color: badgeColor,
                            fontSize: 9.5,
                            fontWeight: FontWeight.w900,
                            letterSpacing: 0.6,
                          ),
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        headline,
                        style: TextStyle(
                          fontSize: 14.5,
                          fontWeight: FontWeight.w800,
                          color: isDark ? Colors.white : const Color(0xFF1B1C20),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),

          // List of recent AED additions (up to 4 items)
          if (displayAeds.isNotEmpty) ...[
            Divider(height: 1, color: isDark ? Colors.white10 : Colors.black.withValues(alpha: 0.05)),
            ListView.separated(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: displayAeds.take(4).length,
              separatorBuilder: (_, _) => Divider(
                height: 1,
                indent: 56,
                color: isDark ? Colors.white10 : Colors.black.withValues(alpha: 0.04),
              ),
              itemBuilder: (ctx, idx) {
                final aed = displayAeds[idx];
                final relativeTime = _formatRelativeTime(aed.timestamp);

                return Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 11),
                  child: Row(
                    children: [
                      Container(
                        width: 32,
                        height: 32,
                        decoration: BoxDecoration(
                          color: const Color(0xFF007AFF).withValues(alpha: 0.1),
                          shape: BoxShape.circle,
                        ),
                        child: const Center(
                          child: Icon(Icons.monitor_heart_rounded, size: 16, color: Color(0xFF007AFF)),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              aed.name,
                              style: TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 13,
                                color: isDark ? Colors.white : const Color(0xFF222328),
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            const SizedBox(height: 2),
                            Text(
                              aed.address,
                              style: TextStyle(
                                fontSize: 11,
                                color: isDark ? Colors.grey[400] : Colors.grey[600],
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                        decoration: BoxDecoration(
                          color: isDark ? Colors.white.withValues(alpha: 0.06) : const Color(0xFFF2F4F7),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          relativeTime,
                          style: TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.bold,
                            color: isDark ? Colors.grey[400] : Colors.grey[700],
                          ),
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
          ],
        ],
      ),
    );
  }

  // --- 3. TOP CONTRIBUTORS LEADERBOARD (USERNAMES ONLY) ---
  Widget _buildLeaderboardSection(bool isDark) {
    return StreamBuilder<List<Map<String, dynamic>>>(
      stream: FirestoreService().getLeaderboardStream(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(
            child: Padding(
              padding: EdgeInsets.all(24),
              child: CircularProgressIndicator(strokeWidth: 2, color: Colors.red),
            ),
          );
        }
        if (snapshot.hasError) {
          return const Text("Unable to load contributors.");
        }
        final users = snapshot.data ?? [];
        if (users.isEmpty) {
          return Container(
            padding: const EdgeInsets.all(20),
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: isDark ? const Color(0xFF1E1F24) : Colors.white,
              borderRadius: BorderRadius.circular(16),
            ),
            child: const Text("Be the first contributor to earn lifesaving points!"),
          );
        }

        return Container(
          decoration: BoxDecoration(
            color: isDark ? const Color(0xFF1E1F24) : Colors.white,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: isDark ? Colors.white12 : Colors.black.withValues(alpha: 0.06),
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.05),
                blurRadius: 12,
                offset: const Offset(0, 3),
              ),
            ],
          ),
          child: Column(
            children: users.asMap().entries.map((entry) {
              final index = entry.key;
              final user = entry.value;
              final points = (user['points'] as num?)?.toInt() ?? 0;
              final isLast = index == users.length - 1;

              // Format strictly as @username, never full name
              final username = _extractUsername(user);

              return Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                    child: Row(
                      children: [
                        // Rank Badge
                        _buildRankBadge(index),
                        const SizedBox(width: 14),

                        // Username display
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                username,
                                style: TextStyle(
                                  fontWeight: FontWeight.w800,
                                  fontSize: 14,
                                  color: isDark ? Colors.white : const Color(0xFF1C1D21),
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                index == 0
                                    ? "Top Lifesaver 👑"
                                    : (index < 3 ? "Champion Responder" : "Active Contributor"),
                                style: TextStyle(
                                  fontSize: 11,
                                  color: isDark ? Colors.grey[400] : Colors.grey[600],
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ],
                          ),
                        ),

                        // Points Badge
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                          decoration: BoxDecoration(
                            color: Colors.red.withValues(alpha: 0.1),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(Icons.star_rounded, size: 14, color: Colors.red),
                              const SizedBox(width: 4),
                              Text(
                                "$points pts",
                                style: const TextStyle(
                                  color: Colors.red,
                                  fontWeight: FontWeight.w900,
                                  fontSize: 12,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (!isLast)
                    Divider(
                      height: 1,
                      indent: 58,
                      color: isDark ? Colors.white10 : Colors.black.withValues(alpha: 0.04),
                    ),
                ],
              );
            }).toList(),
          ),
        );
      },
    );
  }

  // --- EXTRACT USERNAME HELPER ---
  String _extractUsername(Map<String, dynamic> user) {
    final rawUsername = user['username']?.toString().trim();
    if (rawUsername != null && rawUsername.isNotEmpty) {
      return rawUsername.startsWith('@') ? rawUsername : '@$rawUsername';
    }

    // Fallback if user hasn't explicitly set a username field (anonymized username, never real full name)
    final rawName = user['name']?.toString().trim();
    if (rawName != null && rawName.isNotEmpty) {
      final clean = rawName.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]'), '_');
      return '@$clean';
    }

    return '@contributor_${user['points'] ?? 0}';
  }

  // --- RANK BADGE HELPER ---
  Widget _buildRankBadge(int index) {
    if (index == 0) {
      return Container(
        width: 30,
        height: 30,
        decoration: const BoxDecoration(
          gradient: LinearGradient(colors: [Color(0xFFFFD700), Color(0xFFFFA000)]),
          shape: BoxShape.circle,
        ),
        child: const Center(
          child: Text("1", style: TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 13)),
        ),
      );
    } else if (index == 1) {
      return Container(
        width: 30,
        height: 30,
        decoration: BoxDecoration(
          color: Colors.grey[400],
          shape: BoxShape.circle,
        ),
        child: const Center(
          child: Text("2", style: TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 13)),
        ),
      );
    } else if (index == 2) {
      return Container(
        width: 30,
        height: 30,
        decoration: BoxDecoration(
          color: Colors.brown[300],
          shape: BoxShape.circle,
        ),
        child: const Center(
          child: Text("3", style: TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 13)),
        ),
      );
    }

    return Container(
      width: 30,
      height: 30,
      decoration: BoxDecoration(
        color: Colors.grey.withValues(alpha: 0.12),
        shape: BoxShape.circle,
      ),
      child: Center(
        child: Text(
          "${index + 1}",
          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12, color: Colors.grey),
        ),
      ),
    );
  }

  // --- 4. CONTRIBUTE CTA BANNER ---
  Widget _buildContributeBanner(BuildContext context, bool isDark) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF1E1F24) : Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: Colors.red.withValues(alpha: 0.25),
        ),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: Colors.red.withValues(alpha: 0.1),
              shape: BoxShape.circle,
            ),
            child: const Icon(Icons.add_location_alt_rounded, color: Colors.red, size: 24),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  "Know of an unlisted AED?",
                  style: TextStyle(
                    fontWeight: FontWeight.w900,
                    fontSize: 14,
                    color: isDark ? Colors.white : const Color(0xFF1B1C20),
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  "Report a station and earn 10 points on the leaderboard!",
                  style: TextStyle(fontSize: 11.5, color: isDark ? Colors.grey[400] : Colors.grey[600]),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          ElevatedButton(
            onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const ReportAEDPage())),
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.red,
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              elevation: 0,
            ),
            child: const Text("Report", style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
          ),
        ],
      ),
    );
  }

  String _formatRelativeTime(DateTime timestamp) {
    final diff = DateTime.now().difference(timestamp);
    if (diff.inMinutes < 60) {
      final mins = diff.inMinutes.clamp(1, 59);
      return "$mins min ago";
    } else if (diff.inHours < 24) {
      return "${diff.inHours}h ago";
    } else if (diff.inDays < 7) {
      return "${diff.inDays}d ago";
    } else {
      return DateFormat('dd MMM').format(timestamp);
    }
  }
}

// --- 3. AED DISTRIBUTION BY STATE CARD ---
class _StateDistributionCard extends StatefulWidget {
  final List<AEDReport> aeds;
  final bool isDark;

  const _StateDistributionCard({required this.aeds, required this.isDark});

  @override
  State<_StateDistributionCard> createState() => _StateDistributionCardState();
}

class _StateDistributionCardState extends State<_StateDistributionCard> {
  bool _isExpanded = false;

  static const List<String> _malaysianStates = [
    'Penang',
    'Perak',
    'Selangor',
    'Kuala Lumpur',
    'Johor',
    'Kedah',
    'Melaka',
    'Negeri Sembilan',
    'Pahang',
    'Kelantan',
    'Terengganu',
    'Perlis',
    'Sabah',
    'Sarawak',
    'Putrajaya',
    'Labuan',
  ];

  @override
  Widget build(BuildContext context) {
    final isDark = widget.isDark;
    final totalCount = widget.aeds.length;

    // Tally counts per state
    final Map<String, int> counts = {};
    for (final s in _malaysianStates) {
      counts[s] = 0;
    }
    for (final aed in widget.aeds) {
      final state = (aed.state != null && aed.state!.trim().isNotEmpty)
          ? aed.state!.trim()
          : AEDReport.detectMalaysianState(aed.address, aed.lat, aed.lng);
      counts[state] = (counts[state] ?? 0) + 1;
    }

    // Sort entries descending by count, then alphabetically
    final sortedEntries = counts.entries.toList()
      ..sort((a, b) {
        final cmp = b.value.compareTo(a.value);
        if (cmp != 0) return cmp;
        return a.key.compareTo(b.key);
      });

    final activeStatesCount = sortedEntries.where((e) => e.value > 0).length;
    final displayEntries = _isExpanded
        ? sortedEntries
        : sortedEntries.take(4).toList();

    return Container(
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF1E1F24) : Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: isDark ? Colors.white12 : Colors.black.withValues(alpha: 0.06),
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: isDark ? 0.2 : 0.05),
            blurRadius: 12,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Column(
        children: [
          // Header banner
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: const Color(0xFF007AFF).withValues(alpha: 0.1),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(Icons.location_city_rounded, color: Color(0xFF007AFF), size: 18),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        "State Coverage",
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w800,
                          color: isDark ? Colors.white : const Color(0xFF1C1D21),
                        ),
                      ),
                      Text(
                        activeStatesCount == 0
                            ? "No AED reports registered yet"
                            : "$activeStatesCount of 16 states & territories covered",
                        style: TextStyle(
                          fontSize: 11,
                          color: isDark ? Colors.grey[400] : Colors.grey[600],
                        ),
                      ),
                    ],
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                  decoration: BoxDecoration(
                    color: const Color(0xFF007AFF).withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    "$totalCount AEDs",
                    style: const TextStyle(
                      color: Color(0xFF007AFF),
                      fontWeight: FontWeight.w900,
                      fontSize: 11.5,
                    ),
                  ),
                ),
              ],
            ),
          ),
          Divider(
            height: 1,
            color: isDark ? Colors.white10 : Colors.black.withValues(alpha: 0.05),
          ),

          // State Items
          ...displayEntries.asMap().entries.map((entry) {
            final idx = entry.key;
            final item = entry.value;
            final stateName = item.key;
            final count = item.value;
            final percentage = totalCount > 0 ? (count / totalCount) : 0.0;
            final isLast = idx == displayEntries.length - 1;

            return Column(
              children: [
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                  child: Row(
                    children: [
                      // Rank indicator
                      Container(
                        width: 24,
                        height: 24,
                        decoration: BoxDecoration(
                          color: idx < 3 && count > 0
                              ? (idx == 0
                                  ? const Color(0xFFFFD700).withValues(alpha: 0.2)
                                  : (idx == 1
                                      ? Colors.grey.withValues(alpha: 0.2)
                                      : Colors.brown.withValues(alpha: 0.2)))
                              : (isDark ? Colors.white.withValues(alpha: 0.05) : Colors.black.withValues(alpha: 0.04)),
                          shape: BoxShape.circle,
                        ),
                        child: Center(
                          child: Text(
                            "${idx + 1}",
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w900,
                              color: idx < 3 && count > 0
                                  ? (idx == 0
                                      ? Colors.orange.shade800
                                      : (idx == 1 ? Colors.blueGrey : Colors.brown))
                                  : (isDark ? Colors.grey[400] : Colors.grey[600]),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),

                      // State Name + progress bar
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text(
                                  stateName,
                                  style: TextStyle(
                                    fontWeight: FontWeight.w800,
                                    fontSize: 13.5,
                                    color: isDark ? Colors.white : const Color(0xFF1C1D21),
                                  ),
                                ),
                                Text(
                                  "$count ${count == 1 ? 'AED' : 'AEDs'}",
                                  style: TextStyle(
                                    fontWeight: FontWeight.w800,
                                    fontSize: 12.5,
                                    color: count > 0
                                        ? (isDark ? Colors.white : const Color(0xFF1C1D21))
                                        : Colors.grey,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 6),
                            ClipRRect(
                              borderRadius: BorderRadius.circular(4),
                              child: LinearProgressIndicator(
                                value: percentage,
                                minHeight: 6,
                                backgroundColor: isDark ? Colors.white.withValues(alpha: 0.06) : Colors.black.withValues(alpha: 0.05),
                                valueColor: AlwaysStoppedAnimation<Color>(
                                  count > 0
                                      ? (idx == 0 ? Colors.red : const Color(0xFF007AFF))
                                      : Colors.transparent,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                if (!isLast)
                  Divider(
                    height: 1,
                    indent: 52,
                    color: isDark ? Colors.white10 : Colors.black.withValues(alpha: 0.04),
                  ),
              ],
            );
          }),

          // Expand / Collapse Footer
          InkWell(
            borderRadius: const BorderRadius.vertical(bottom: Radius.circular(20)),
            onTap: () => setState(() => _isExpanded = !_isExpanded),
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(vertical: 12),
              decoration: BoxDecoration(
                color: isDark ? Colors.white.withValues(alpha: 0.02) : const Color(0xFFF9FAFC),
                borderRadius: const BorderRadius.vertical(bottom: Radius.circular(20)),
                border: Border(
                  top: BorderSide(color: isDark ? Colors.white10 : Colors.black.withValues(alpha: 0.05)),
                ),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    _isExpanded
                        ? "Show Top States"
                        : "Show All States (${sortedEntries.length})",
                    style: const TextStyle(
                      color: Color(0xFF007AFF),
                      fontWeight: FontWeight.bold,
                      fontSize: 12.5,
                    ),
                  ),
                  const SizedBox(width: 4),
                  Icon(
                    _isExpanded ? Icons.keyboard_arrow_up_rounded : Icons.keyboard_arrow_down_rounded,
                    size: 18,
                    color: const Color(0xFF007AFF),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
