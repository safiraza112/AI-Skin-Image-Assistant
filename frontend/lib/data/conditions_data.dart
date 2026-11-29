/// Local clinical reference data for the 6 AI-supported conditions.
/// Used by the Encyclopedia, Home cards, demo samples and to enrich reports.
/// The `id` values match `condition_id` returned by the FastAPI backend.
class SkinCondition {
  final String id;
  final String name;
  final String shortName;
  final String backendName;
  final String category;
  final String urgencyLevel; // routine | prompt | urgent
  final String urgencyLabel;
  final String urgencyTitle;
  final String urgencyText;
  final String description;
  final List<String> visualMarkers;
  final List<String> careTips;
  final List<String> redFlags;
  final String patternType;

  const SkinCondition({
    required this.id,
    required this.name,
    required this.shortName,
    required this.backendName,
    required this.category,
    required this.urgencyLevel,
    required this.urgencyLabel,
    required this.urgencyTitle,
    required this.urgencyText,
    required this.description,
    required this.visualMarkers,
    required this.careTips,
    required this.redFlags,
    required this.patternType,
  });
}

class SkinConditions {
  SkinConditions._();

  static const List<SkinCondition> all = [
    SkinCondition(
      id: 'acne',
      name: 'Mild Acne Vulgaris',
      shortName: 'Acne Vulgaris',
      backendName: 'Acne Vulgaris',
      category: 'Inflammatory Follicular Condition',
      urgencyLevel: 'routine',
      urgencyLabel: 'Routine Care',
      urgencyTitle: 'Dermatologist Advice: Routine Check',
      urgencyText:
          'Usually responds well to gentle non-comedogenic skincare. Consult a dermatologist if nodules become deep, painful, or leave dark scars.',
      description:
          'Acne vulgaris occurs when hair follicles become clogged with excess sebum and dead skin cells, causing whiteheads, blackheads, and localized inflammatory papules.',
      visualMarkers: ['Red Papules', 'Sebum Congestion', 'Mild Erythema', 'Follicular Swelling'],
      careTips: [
        'Cleanse gently twice daily using a mild, pH-balanced non-comedogenic face wash.',
        'Never squeeze or pop blemishes to avoid bacterial spread and post-inflammatory hyperpigmentation.',
        'Apply oil-free hydration and broad-spectrum SPF 50+ sunscreen daily.',
      ],
      redFlags: [
        'Deep, painful cystic nodules under the skin surface.',
        'Rapid spreading accompanied by warmth or pus discharge.',
        'Persistent scarring or dark marks unresponsive after 6 weeks.',
      ],
      patternType: 'acne',
    ),
    SkinCondition(
      id: 'eczema',
      name: 'Atopic Eczema (Dermatitis)',
      shortName: 'Atopic Eczema',
      backendName: 'Atopic Eczema',
      category: 'Chronic Skin Barrier Inflammation',
      urgencyLevel: 'prompt',
      urgencyLabel: 'Doctor Visit',
      urgencyTitle: 'Dermatologist Advice: Schedule Visit',
      urgencyText:
          'A dermatologist can prescribe targeted barrier-repair creams to calm flare-ups and prevent secondary skin infection.',
      description:
          'Atopic dermatitis impairs the skin’s protective moisture barrier, leading to dry, intensely itchy, inflamed erythematous patches.',
      visualMarkers: ['Dry Flaky Plaques', 'Erythema (Redness)', 'Pruritus (Itching)', 'Xerosis (Dryness)'],
      careTips: [
        'Apply thick, fragrance-free ceramide ointment within 3 minutes after showering.',
        'Use lukewarm water instead of hot baths and avoid scented soaps.',
        'Wear soft, breathable 100% cotton clothing to minimize friction.',
      ],
      redFlags: [
        'Yellowish crusting, oozing fluid, or pus (signs of secondary infection).',
        'Severe itching disrupting sleep or daily activities.',
        'Cracked, bleeding skin patches that fail to improve with emollients.',
      ],
      patternType: 'eczema',
    ),
    SkinCondition(
      id: 'fungal',
      name: 'Tinea Corporis (Ringworm)',
      shortName: 'Fungal Infection',
      backendName: 'Fungal Infection',
      category: 'Superficial Dermatophyte Infection',
      urgencyLevel: 'prompt',
      urgencyLabel: 'Doctor Visit',
      urgencyTitle: 'Dermatologist Advice: Medical Evaluation',
      urgencyText:
          'Requires proper antifungal therapy. Do NOT apply over-the-counter steroid creams, which can worsen fungal growth (Tinea Incognito).',
      description:
          'Tinea corporis is a contagious superficial fungal infection presenting as an annular (ring-shaped) erythematous plaque with a raised scaly border and central clearing.',
      visualMarkers: ['Annular Ring Border', 'Raised Scaly Edge', 'Central Clearing', 'Active Margin'],
      careTips: [
        'Keep the affected skin area clean, cool, and completely dry.',
        'Wash clothes, bedsheets, and towels daily in hot water; do not share personal items.',
        'Consult a doctor or pharmacist for appropriate topical antifungal guidance.',
      ],
      redFlags: [
        'Multiple expanding rings spreading rapidly across the body.',
        'Involvement of scalp hair follicles or nails.',
        'No improvement after 2 weeks of standard hygiene and care.',
      ],
      patternType: 'fungal',
    ),
    SkinCondition(
      id: 'psoriasis',
      name: 'Plaque Psoriasis',
      shortName: 'Plaque Psoriasis',
      backendName: 'Plaque Psoriasis',
      category: 'Immune-Mediated Keratinocyte Disorder',
      urgencyLevel: 'prompt',
      urgencyLabel: 'Doctor Visit',
      urgencyTitle: 'Dermatologist Advice: Specialist Plan',
      urgencyText:
          'Psoriasis is a chronic autoimmune skin condition best managed with a tailored long-term dermatologist regimen.',
      description:
          'Plaque psoriasis accelerates epidermal cell turnover, resulting in well-demarcated raised salmon-red plaques topped with silvery-white scales.',
      visualMarkers: ['Silvery-White Scales', 'Sharp Plaque Border', 'Raised Erythema', 'Dry Fissures'],
      careTips: [
        'Keep plaques softened with rich fragrance-free emollients or petroleum jelly.',
        'Avoid picking or scraping scales (Koebner phenomenon can trigger new plaques).',
        'Manage stress levels and protect skin from harsh dry weather.',
      ],
      redFlags: [
        'Joint stiffness, swelling, or pain (screen for psoriatic arthritis).',
        'Widespread redness covering large body surface areas.',
        'Painful bleeding fissures over elbows, knees, or scalp.',
      ],
      patternType: 'psoriasis',
    ),
    SkinCondition(
      id: 'lesion',
      name: 'Atypical Pigmented Lesion',
      shortName: 'Suspicious Lesion',
      backendName: 'Suspicious Lesion',
      category: 'Pigmented Nevus / Dermoscopy Alert',
      urgencyLevel: 'urgent',
      urgencyLabel: 'High Priority',
      urgencyTitle: 'Priority Dermatologist Exam Recommended',
      urgencyText:
          'Irregular border asymmetry and multi-tone pigmentation require an in-person dermoscopy evaluation by a certified dermatologist promptly.',
      description:
          'Pigmented skin lesions exhibiting ABCDE warning signs (Asymmetry, Border irregularity, Color variation) require clinical dermoscopy to exclude atypical dysplasia.',
      visualMarkers: ['Asymmetric Shape', 'Irregular Border', 'Multi-Tone Pigment', 'Needs Dermoscopy'],
      careTips: [
        'Book an in-person dermatology appointment promptly for dermoscopic imaging.',
        'Shield the lesion from direct sunlight using clothing and SPF 50+ sunscreen.',
        'Never attempt home removal, acids, or abrasive scrubs on pigmented spots.',
      ],
      redFlags: [
        'Rapid change in size, shape, elevation, or dark color over weeks.',
        'Spontaneous bleeding, itching, crusting, or ulceration.',
        'Appearance of a "rogue" dark spot distinct from all other moles.',
      ],
      patternType: 'lesion',
    ),
    SkinCondition(
      id: 'healthy',
      name: 'Normal Healthy Skin Tissue',
      shortName: 'Healthy Skin',
      backendName: 'Healthy Skin',
      category: 'No Acute Dermatological Anomaly',
      urgencyLevel: 'routine',
      urgencyLabel: 'Healthy Baseline',
      urgencyTitle: 'No Immediate Dermatological Concern',
      urgencyText:
          'Skin texture and pigmentation appear uniform. Continue daily sun protection and routine skin self-checks.',
      description:
          'The analyzed skin patch demonstrates normal epidermal texture, even melanin distribution, and no signs of acute inflammation or fungal scaling.',
      visualMarkers: ['Uniform Tone', 'Intact Barrier', 'No Erythema', 'Normal Texture'],
      careTips: [
        'Maintain daily hydration and use a gentle pH-balanced cleanser.',
        'Apply broad-spectrum SPF 30–50 sunscreen every morning.',
        'Perform monthly self-checks for any new or changing skin spots.',
      ],
      redFlags: [
        'Any newly emerging persistent rash, bump, or non-healing sore.',
        'Unexplained itching or discoloration lasting more than 2 weeks.',
      ],
      patternType: 'healthy',
    ),
  ];

  static const List<String> bodyAreas = [
    'Face / Neck',
    'Arms / Hands',
    'Torso / Back',
    'Scalp / Hairline',
    'Legs / Feet',
  ];

  static const List<String> symptomOptions = ['Itching', 'Redness', 'Scaling', 'Tenderness', 'Dryness'];

  static SkinCondition? byId(String? id) {
    if (id == null || id.isEmpty) return null;
    for (final c in all) {
      if (c.id == id) return c;
    }
    return null;
  }

  /// Maps a backend display name (e.g. "Healthy Skin") to the local condition.
  static SkinCondition? byBackendName(String? name) {
    if (name == null || name.isEmpty) return null;
    final n = name.trim().toLowerCase();
    for (final c in all) {
      if (c.backendName.toLowerCase() == n || c.name.toLowerCase() == n || c.shortName.toLowerCase() == n) {
        return c;
      }
    }
    return null;
  }

  static SkinCondition resolve({String? id, String? name}) =>
      byId(id) ?? byBackendName(name) ?? all.first;
}

/// Static project / developer info shown in Profile and the export card.
class AppInfo {
  AppInfo._();
  static const String developer = 'Safi Raza';
  static const String seatNo = 'BSE-24S-069';
  static const String department = 'Dept. of Software Engineering, SMIU';
  static const String supervisor = 'Miss Iqra Iqbal';
  static const String university = 'Sindh Madressatul Islam University, Karachi';
  static const String modelName = 'MobileNetV2';
}
