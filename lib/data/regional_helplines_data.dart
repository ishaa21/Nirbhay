/// Regional & State-wise Indian safety and emergency helpline directory.
/// Used by [HelplinesScreen] to surface location-matched helpline numbers
/// based on the user's GPS-detected state/city or manual selection.
class RegionalHelplineEntry {
  final String title;
  final String number;
  final String displayNumber;
  final String category;
  final String description;

  const RegionalHelplineEntry({
    required this.title,
    required this.number,
    String? displayNumber,
    required this.category,
    required this.description,
  }) : displayNumber = displayNumber ?? number;
}

class RegionalHelplinesData {
  /// Canonical list of all Indian States & Union Territories supported.
  static const List<String> allRegions = [
    'All India (National)',
    'Andhra Pradesh',
    'Arunachal Pradesh',
    'Assam',
    'Bihar',
    'Chandigarh',
    'Chhattisgarh',
    'Dadra and Nagar Haveli and Daman and Diu',
    'Delhi NCR',
    'Goa',
    'Gujarat',
    'Haryana',
    'Himachal Pradesh',
    'Jammu and Kashmir',
    'Jharkhand',
    'Karnataka',
    'Kerala',
    'Ladakh',
    'Lakshadweep',
    'Madhya Pradesh',
    'Maharashtra',
    'Manipur',
    'Meghalaya',
    'Mizoram',
    'Nagaland',
    'Odisha',
    'Puducherry',
    'Punjab',
    'Rajasthan',
    'Sikkim',
    'Tamil Nadu',
    'Telangana',
    'Tripura',
    'Uttar Pradesh',
    'Uttarakhand',
    'West Bengal',
    'Andaman and Nicobar Islands',
  ];

  /// Standard All-India fallback helplines available in every state/UT.
  static const List<RegionalHelplineEntry> nationalSafetyHelplines = [
    RegionalHelplineEntry(
      title: 'Emergency Response Support (ERSS)',
      number: '112',
      category: 'Police • Fire • Medical',
      description: 'Single pan-India emergency number for immediate dispatch.',
    ),
    RegionalHelplineEntry(
      title: 'Police Control Room',
      number: '100',
      category: 'Police',
      description: 'Direct local police control room for urgent assistance.',
    ),
    RegionalHelplineEntry(
      title: 'Women Helpline (All-India)',
      number: '181',
      category: 'Women Safety',
      description: '24/7 toll-free women in distress & Sakhi One Stop Centre.',
    ),
    RegionalHelplineEntry(
      title: 'Women Police Helpline',
      number: '1091',
      category: 'Women Safety',
      description: 'Dedicated police helpline for women facing harassment or danger.',
    ),
    RegionalHelplineEntry(
      title: 'Emergency Ambulance',
      number: '108',
      displayNumber: '108 / 102',
      category: 'Medical',
      description: '24/7 emergency medical & trauma ambulance service.',
    ),
    RegionalHelplineEntry(
      title: 'Fire & Rescue Service',
      number: '101',
      category: 'Fire',
      description: 'Immediate fire brigade and rescue response.',
    ),
  ];

  /// State/UT-specific helpline entries mapped by canonical region name.
  static const Map<String, List<RegionalHelplineEntry>> _stateHelplines = {
    'Gujarat': [
      RegionalHelplineEntry(
        title: '181 Abhayam Women Helpline',
        number: '181',
        category: 'Women Safety',
        description: 'Gujarat 24/7 Women Helpline with rescue van & counseling.',
      ),
      RegionalHelplineEntry(
        title: 'Gujarat Police Emergency',
        number: '112',
        displayNumber: '112 / 100',
        category: 'Police',
        description: 'Statewide police PCR dispatch & citizen safety desk.',
      ),
      RegionalHelplineEntry(
        title: 'Women Police Helpline (Gujarat)',
        number: '1091',
        category: 'Women Safety',
        description: 'Direct women police cell for street & domestic emergencies.',
      ),
      RegionalHelplineEntry(
        title: 'EMRI 108 Ambulance (Gujarat)',
        number: '108',
        category: 'Medical',
        description: 'Free 24/7 emergency medical & trauma ambulance across Gujarat.',
      ),
      RegionalHelplineEntry(
        title: 'Fire & Emergency Services',
        number: '101',
        category: 'Fire',
        description: 'Municipal fire & rescue dispatch across Gujarat.',
      ),
    ],
    'Delhi NCR': [
      RegionalHelplineEntry(
        title: 'Delhi Police Women Helpline',
        number: '1091',
        category: 'Women Safety',
        description: '24/7 Delhi Police women safety & PCR dispatch.',
      ),
      RegionalHelplineEntry(
        title: 'Delhi Commission for Women (DCW)',
        number: '181',
        category: 'Women Safety',
        description: 'Crisis intervention, legal aid & shelter support in Delhi.',
      ),
      RegionalHelplineEntry(
        title: 'Delhi Police Emergency',
        number: '112',
        displayNumber: '112 / 100',
        category: 'Police',
        description: 'Centralized Delhi NCR police control room.',
      ),
      RegionalHelplineEntry(
        title: 'Delhi Traffic Police Helpline',
        number: '1095',
        category: 'Traffic • Road',
        description: '24/7 road emergency & traffic assistance in Delhi NCR.',
      ),
      RegionalHelplineEntry(
        title: 'CATS Ambulance (Delhi)',
        number: '102',
        displayNumber: '102 / 108',
        category: 'Medical',
        description: 'Centralized Accident & Trauma Services ambulance.',
      ),
    ],
    'Maharashtra': [
      RegionalHelplineEntry(
        title: 'Mumbai / State Women & Child Helpline',
        number: '103',
        category: 'Women Safety',
        description: 'Dedicated police helpline for women & children in distress.',
      ),
      RegionalHelplineEntry(
        title: 'Maharashtra Women Helpline',
        number: '181',
        displayNumber: '181 / 1091',
        category: 'Women Safety',
        description: '24/7 state women safety, Sakhi centre & police support.',
      ),
      RegionalHelplineEntry(
        title: 'Maharashtra Police Emergency',
        number: '112',
        displayNumber: '112 / 100',
        category: 'Police',
        description: 'Rapid PCR response across Mumbai, Pune, Nagpur & state.',
      ),
      RegionalHelplineEntry(
        title: 'MEMS 108 Ambulance',
        number: '108',
        category: 'Medical',
        description: 'Maharashtra Emergency Medical Services 24/7 ambulance.',
      ),
      RegionalHelplineEntry(
        title: 'Fire & Rescue',
        number: '101',
        category: 'Fire',
        description: 'State & municipal fire brigade emergency line.',
      ),
    ],
    'Karnataka': [
      RegionalHelplineEntry(
        title: 'Karnataka Women Helpline (Mahila Sahayavani)',
        number: '181',
        category: 'Women Safety',
        description: '24/7 state helpline for women in distress.',
      ),
      RegionalHelplineEntry(
        title: 'Bengaluru / State Women Police',
        number: '1091',
        category: 'Women Safety',
        description: 'Direct police response for harassment & safety threats.',
      ),
      RegionalHelplineEntry(
        title: 'Karnataka Police Emergency',
        number: '112',
        displayNumber: '112 / 100',
        category: 'Police',
        description: 'Unified emergency response & Hoysala patrol dispatch.',
      ),
      RegionalHelplineEntry(
        title: 'Arogya Kavacha Ambulance',
        number: '108',
        category: 'Medical',
        description: '24/7 free emergency medical & accident ambulance.',
      ),
    ],
    'Uttar Pradesh': [
      RegionalHelplineEntry(
        title: 'UP Women Power Line',
        number: '1090',
        category: 'Women Safety',
        description: '24/7 dedicated UP Police helpline against harassment & stalking.',
      ),
      RegionalHelplineEntry(
        title: 'UP Women Helpline',
        number: '181',
        category: 'Women Safety',
        description: 'Statewide women crisis & Asha Jyoti Kendra support.',
      ),
      RegionalHelplineEntry(
        title: 'UP-112 Police Emergency',
        number: '112',
        category: 'Police',
        description: 'Rapid PRV dispatch across all districts of Uttar Pradesh.',
      ),
      RegionalHelplineEntry(
        title: 'UP Emergency Ambulance',
        number: '108',
        displayNumber: '108 / 102',
        category: 'Medical',
        description: '24/7 emergency medical & maternal ambulance service.',
      ),
    ],
    'Tamil Nadu': [
      RegionalHelplineEntry(
        title: 'Tamil Nadu Women Helpline',
        number: '181',
        category: 'Women Safety',
        description: '24/7 state helpline for women safety & legal support.',
      ),
      RegionalHelplineEntry(
        title: 'TN Women Police Helpline',
        number: '1091',
        category: 'Women Safety',
        description: 'All-Women Police Station & Kavalan SOS dispatch.',
      ),
      RegionalHelplineEntry(
        title: 'Tamil Nadu Police Emergency',
        number: '112',
        displayNumber: '112 / 100',
        category: 'Police',
        description: 'Statewide police emergency control room.',
      ),
      RegionalHelplineEntry(
        title: '108 Ambulance (Tamil Nadu)',
        number: '108',
        category: 'Medical',
        description: 'Free 24/7 emergency medical & accident ambulance.',
      ),
    ],
    'Telangana': [
      RegionalHelplineEntry(
        title: 'Telangana Women Helpline',
        number: '181',
        category: 'Women Safety',
        description: '24/7 women support, Bharosa & Sakhi centre assistance.',
      ),
      RegionalHelplineEntry(
        title: 'Telangana Police & SHE Teams',
        number: '100',
        displayNumber: '100 / 112',
        category: 'Police • Women Safety',
        description: 'Immediate police & SHE Teams response across Telangana.',
      ),
      RegionalHelplineEntry(
        title: '108 Ambulance (Telangana)',
        number: '108',
        category: 'Medical',
        description: '24/7 emergency medical & trauma ambulance.',
      ),
    ],
    'Andhra Pradesh': [
      RegionalHelplineEntry(
        title: 'Andhra Pradesh Women Helpline',
        number: '181',
        category: 'Women Safety',
        description: '24/7 state helpline for women in distress.',
      ),
      RegionalHelplineEntry(
        title: 'AP Police & Disha Emergency',
        number: '112',
        displayNumber: '112 / 100',
        category: 'Police • Women Safety',
        description: 'Rapid police & Disha patrol dispatch.',
      ),
      RegionalHelplineEntry(
        title: '108 Ambulance (AP)',
        number: '108',
        category: 'Medical',
        description: '24/7 emergency medical ambulance.',
      ),
    ],
    'West Bengal': [
      RegionalHelplineEntry(
        title: 'West Bengal Women Helpline',
        number: '1091',
        displayNumber: '1091 / 181',
        category: 'Women Safety',
        description: 'Kolkata & West Bengal Police women safety desk.',
      ),
      RegionalHelplineEntry(
        title: 'West Bengal Police Emergency',
        number: '100',
        displayNumber: '100 / 112',
        category: 'Police',
        description: '24/7 police control room dispatch.',
      ),
      RegionalHelplineEntry(
        title: 'Emergency Ambulance',
        number: '102',
        displayNumber: '102 / 108',
        category: 'Medical',
        description: '24/7 emergency medical transport.',
      ),
    ],
    'Rajasthan': [
      RegionalHelplineEntry(
        title: 'Garima Women Helpline (Rajasthan)',
        number: '1090',
        displayNumber: '1090 / 181',
        category: 'Women Safety',
        description: '24/7 helpline against women harassment & distress.',
      ),
      RegionalHelplineEntry(
        title: 'Rajasthan Women Police',
        number: '1091',
        category: 'Women Safety',
        description: 'State police women safety & Abhay Command Centre.',
      ),
      RegionalHelplineEntry(
        title: 'Rajasthan Police Emergency',
        number: '112',
        displayNumber: '112 / 100',
        category: 'Police',
        description: 'Statewide police PCR response.',
      ),
      RegionalHelplineEntry(
        title: '108 Ambulance (Rajasthan)',
        number: '108',
        category: 'Medical',
        description: 'Free 24/7 emergency medical ambulance.',
      ),
    ],
    'Kerala': [
      RegionalHelplineEntry(
        title: 'Kerala Vanitha / Pink Police Helpline',
        number: '1515',
        category: 'Women Safety',
        description: 'Kerala Police Pink Patrol & Vanitha cell support.',
      ),
      RegionalHelplineEntry(
        title: 'Mithra Women Helpline (Kerala)',
        number: '181',
        displayNumber: '181 / 1091',
        category: 'Women Safety',
        description: '24/7 women emergency & shelter support.',
      ),
      RegionalHelplineEntry(
        title: 'Kerala Police ERSS',
        number: '112',
        category: 'Police',
        description: 'Unified emergency response across Kerala.',
      ),
      RegionalHelplineEntry(
        title: 'Kaniv 108 Ambulance',
        number: '108',
        category: 'Medical',
        description: '24/7 emergency medical ambulance service.',
      ),
    ],
    'Madhya Pradesh': [
      RegionalHelplineEntry(
        title: 'MP Women Helpline',
        number: '1090',
        displayNumber: '1090 / 181',
        category: 'Women Safety',
        description: '24/7 women safety & Urja Mahila Help Desk.',
      ),
      RegionalHelplineEntry(
        title: 'MP Dial-100 / 112 Police',
        number: '112',
        displayNumber: '112 / 100',
        category: 'Police',
        description: 'Statewide First Response Vehicle (FRV) police dispatch.',
      ),
      RegionalHelplineEntry(
        title: '108 Ambulance (MP)',
        number: '108',
        category: 'Medical',
        description: '24/7 emergency medical ambulance.',
      ),
    ],
    'Punjab': [
      RegionalHelplineEntry(
        title: 'Punjab Women & Citizen Helpline',
        number: '181',
        displayNumber: '181 / 1091',
        category: 'Women Safety',
        description: '24/7 Punjab Police women safety & Saanjh Kendra.',
      ),
      RegionalHelplineEntry(
        title: 'Punjab Police Emergency',
        number: '112',
        category: 'Police',
        description: 'Unified emergency police dispatch.',
      ),
      RegionalHelplineEntry(
        title: '108 Ambulance (Punjab)',
        number: '108',
        category: 'Medical',
        description: '24/7 free emergency ambulance service.',
      ),
    ],
    'Haryana': [
      RegionalHelplineEntry(
        title: 'Haryana Women Helpline',
        number: '1091',
        displayNumber: '1091 / 181',
        category: 'Women Safety',
        description: '24/7 Haryana Police Durga Shakti & women desk.',
      ),
      RegionalHelplineEntry(
        title: 'Haryana Dial-112',
        number: '112',
        category: 'Police',
        description: 'Statewide Emergency Response Vehicle (ERV) dispatch.',
      ),
      RegionalHelplineEntry(
        title: '108 Ambulance (Haryana)',
        number: '108',
        category: 'Medical',
        description: '24/7 emergency medical ambulance.',
      ),
    ],
  };

  /// Matches a reverse-geocoded [state], [city], and/or [formattedLocation]
  /// string to a canonical region name in [allRegions], or returns null if unrecognized.
  static String? resolveRegion({
    String? state,
    String? city,
    String? formattedLocation,
  }) {
    final combined = '${state ?? ''} ${city ?? ''} ${formattedLocation ?? ''}'
        .toLowerCase()
        .trim();
    if (combined.isEmpty) return null;

    // Special NCR / UT / city aliases
    if (combined.contains('delhi') ||
        combined.contains('new delhi') ||
        combined.contains('noida') ||
        combined.contains('gurugram') ||
        combined.contains('gurgaon') ||
        combined.contains('faridabad') ||
        combined.contains('ghaziabad')) {
      return 'Delhi NCR';
    }
    if (combined.contains('mumbai') ||
        combined.contains('pune') ||
        combined.contains('nagpur') ||
        combined.contains('nashik') ||
        combined.contains('thane')) {
      return 'Maharashtra';
    }
    if (combined.contains('ahmedabad') ||
        combined.contains('vadodara') ||
        combined.contains('baroda') ||
        combined.contains('surat') ||
        combined.contains('rajkot') ||
        combined.contains('gandhinagar')) {
      return 'Gujarat';
    }
    if (combined.contains('bengaluru') ||
        combined.contains('bangalore') ||
        combined.contains('mysuru') ||
        combined.contains('mysore') ||
        combined.contains('mangaluru')) {
      return 'Karnataka';
    }
    if (combined.contains('hyderabad') || combined.contains('warangal')) {
      return 'Telangana';
    }
    if (combined.contains('chennai') ||
        combined.contains('coimbatore') ||
        combined.contains('madurai')) {
      return 'Tamil Nadu';
    }
    if (combined.contains('kolkata') ||
        combined.contains('howrah') ||
        combined.contains('siliguri')) {
      return 'West Bengal';
    }
    if (combined.contains('jaipur') ||
        combined.contains('udaipur') ||
        combined.contains('jodhpur') ||
        combined.contains('kota')) {
      return 'Rajasthan';
    }
    if (combined.contains('lucknow') ||
        combined.contains('kanpur') ||
        combined.contains('varanasi') ||
        combined.contains('agra')) {
      return 'Uttar Pradesh';
    }
    if (combined.contains('kochi') ||
        combined.contains('thiruvananthapuram') ||
        combined.contains('kozhikode')) {
      return 'Kerala';
    }
    if (combined.contains('chandigarh')) {
      return 'Chandigarh';
    }
    if (combined.contains('daman') ||
        combined.contains('diu') ||
        combined.contains('dadra') ||
        combined.contains('nagar haveli')) {
      return 'Dadra and Nagar Haveli and Daman and Diu';
    }
    if (combined.contains('jammu') || combined.contains('kashmir')) {
      return 'Jammu and Kashmir';
    }
    if (combined.contains('andaman') || combined.contains('nicobar')) {
      return 'Andaman and Nicobar Islands';
    }

    // Match against canonical state/UT names
    for (final region in allRegions) {
      if (region == 'All India (National)') continue;
      if (combined.contains(region.toLowerCase())) {
        return region;
      }
    }
    return null;
  }

  /// Returns the list of safety helplines for [region].
  /// For states with custom entries in [_stateHelplines], returns those;
  /// for other Indian states/UTs, returns tailored state-labeled standard helplines.
  static List<RegionalHelplineEntry> getHelplinesForRegion(String? region) {
    if (region == null || region == 'All India (National)') {
      return nationalSafetyHelplines;
    }
    final custom = _stateHelplines[region];
    if (custom != null) {
      return custom;
    }
    return [
      RegionalHelplineEntry(
        title: '$region Police Emergency (ERSS)',
        number: '112',
        displayNumber: '112 / 100',
        category: 'Police',
        description: '24/7 unified police & emergency dispatch in $region.',
      ),
      RegionalHelplineEntry(
        title: '$region Women Helpline',
        number: '181',
        displayNumber: '181 / 1091',
        category: 'Women Safety',
        description: '24/7 women in distress & Sakhi One Stop Centre in $region.',
      ),
      RegionalHelplineEntry(
        title: '$region Emergency Ambulance',
        number: '108',
        displayNumber: '108 / 102',
        category: 'Medical',
        description: '24/7 emergency medical & trauma ambulance in $region.',
      ),
      const RegionalHelplineEntry(
        title: 'Fire & Rescue Service',
        number: '101',
        category: 'Fire',
        description: 'Immediate fire brigade and rescue response.',
      ),
    ];
  }
}
