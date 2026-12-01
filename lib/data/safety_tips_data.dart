class SafetyTipItem {
  final String category;
  final String title;
  final String message;

  const SafetyTipItem({
    required this.category,
    required this.title,
    required this.message,
  });

  Map<String, String> toMap() => {
    'category': category,
    'title': title,
    'message': message,
  };
}

const List<String> kSafetyTipCategories = [
  'Personal safety',
  'Travel safety',
  'Public transport safety',
  'Digital and online safety',
  'Emergency preparedness',
  'Night-time safety',
  'Stranger awareness',
  'Location-sharing safety',
  'Self-protection awareness',
  'Emergency contact preparedness',
];

const List<SafetyTipItem> kCuratedSafetyTips = [
  // 1. Personal safety
  SafetyTipItem(
    category: 'Personal safety',
    title: 'Your Daily Safety Tip',
    message: 'Stay aware of your surroundings and keep one ear free if wearing earphones in public.',
  ),
  SafetyTipItem(
    category: 'Personal safety',
    title: 'Trust Your Instincts',
    message: 'If a place or situation feels uncomfortable, move to a well-lit, populated area right away.',
  ),
  SafetyTipItem(
    category: 'Personal safety',
    title: 'Stay Aware, Stay Safe',
    message: 'Keep your keys or safety tools easily accessible before approaching your door or vehicle.',
  ),
  SafetyTipItem(
    category: 'Personal safety',
    title: 'Your Daily Safety Tip',
    message: 'Walk with steady posture and purpose, scanning exits and nearby shops as you move.',
  ),
  SafetyTipItem(
    category: 'Personal safety',
    title: 'Quick Awareness Check',
    message: 'Minimize looking down at your phone while walking in unfamiliar or quiet streets.',
  ),

  // 2. Travel safety
  SafetyTipItem(
    category: 'Travel safety',
    title: 'Your Daily Safety Tip',
    message: 'Before getting into a cab, verify the vehicle number and share your ride details with someone you trust.',
  ),
  SafetyTipItem(
    category: 'Travel safety',
    title: 'Smart Travel Habit',
    message: 'Check child-lock settings on cab rear doors and sit behind the driver or near the door.',
  ),
  SafetyTipItem(
    category: 'Travel safety',
    title: 'Stay Aware, Stay Safe',
    message: 'Save offline maps for areas you travel through in case mobile data drops.',
  ),
  SafetyTipItem(
    category: 'Travel safety',
    title: 'Your Daily Safety Tip',
    message: 'Confirm the driver name and route on your map before starting any booked ride.',
  ),
  SafetyTipItem(
    category: 'Travel safety',
    title: 'Travel Prepared',
    message: 'Keep a small amount of emergency cash and a backup ID card separate from your main wallet.',
  ),

  // 3. Public transport safety
  SafetyTipItem(
    category: 'Public transport safety',
    title: 'Your Daily Safety Tip',
    message: 'Wait near well-lit areas, station staff, or CCTV-covered zones when using buses or trains.',
  ),
  SafetyTipItem(
    category: 'Public transport safety',
    title: 'Transit Tip',
    message: 'Choose busier train coaches or seats near the driver or conductor during off-peak hours.',
  ),
  SafetyTipItem(
    category: 'Public transport safety',
    title: 'Stay Aware, Stay Safe',
    message: 'Know the last-mile route from your transit stop to your destination before boarding.',
  ),
  SafetyTipItem(
    category: 'Public transport safety',
    title: 'Your Daily Safety Tip',
    message: 'Keep bags zipped and held in front of you in crowded stations and buses.',
  ),
  SafetyTipItem(
    category: 'Public transport safety',
    title: 'Transit Readiness',
    message: 'Note the coach or bus number when boarding so you can share it quickly if needed.',
  ),

  // 4. Digital and online safety
  SafetyTipItem(
    category: 'Digital and online safety',
    title: 'Digital Safety Tip',
    message: 'Turn on two-factor authentication on your email, banking, and social media accounts.',
  ),
  SafetyTipItem(
    category: 'Digital and online safety',
    title: 'Privacy Check',
    message: 'Avoid posting real-time location tags on public social media while you are still at a venue.',
  ),
  SafetyTipItem(
    category: 'Digital and online safety',
    title: 'Your Daily Safety Tip',
    message: 'Review app permissions regularly and disable location access for apps that do not need it.',
  ),
  SafetyTipItem(
    category: 'Digital and online safety',
    title: 'Stay Safe Online',
    message: 'Never share OTPs, verification links, or personal IDs with unknown callers or messages.',
  ),
  SafetyTipItem(
    category: 'Digital and online safety',
    title: 'Digital Hygiene',
    message: 'Use a strong screen lock PIN or biometrics and keep lock-screen message previews hidden.',
  ),

  // 5. Emergency preparedness
  SafetyTipItem(
    category: 'Emergency preparedness',
    title: 'Stay Aware, Stay Safe',
    message: 'Keep your phone charged before travelling and save emergency contacts for quick access.',
  ),
  SafetyTipItem(
    category: 'Emergency preparedness',
    title: 'Emergency Readiness',
    message: 'Carry a compact power bank in your bag so your phone stays reachable on long trips.',
  ),
  SafetyTipItem(
    category: 'Emergency preparedness',
    title: 'Your Daily Safety Tip',
    message: 'Know how to trigger Nirbhay SOS quickly and keep your location services enabled when out.',
  ),
  SafetyTipItem(
    category: 'Emergency preparedness',
    title: 'Quick Access Tip',
    message: 'Memorize at least two trusted phone numbers in case your phone battery runs out.',
  ),
  SafetyTipItem(
    category: 'Emergency preparedness',
    title: 'Be Prepared',
    message: 'Note the nearest police station, hospital, or 24-hour store along your regular commute.',
  ),

  // 6. Night-time safety
  SafetyTipItem(
    category: 'Night-time safety',
    title: 'Night Safety Tip',
    message: 'Stick to well-lit main roads at night even if a shortcut looks slightly faster.',
  ),
  SafetyTipItem(
    category: 'Night-time safety',
    title: 'Your Daily Safety Tip',
    message: 'Let a trusted person know when you leave and when you reach home after dark.',
  ),
  SafetyTipItem(
    category: 'Night-time safety',
    title: 'Stay Aware, Stay Safe',
    message: 'Check the surroundings before stepping out of a building or vehicle at night.',
  ),
  SafetyTipItem(
    category: 'Night-time safety',
    title: 'Evening Travel Tip',
    message: 'Park in well-lit spots close to entrances or security booths whenever possible.',
  ),
  SafetyTipItem(
    category: 'Night-time safety',
    title: 'Your Daily Safety Tip',
    message: 'Use Nirbhay Share Journey when travelling late so trusted contacts can follow your route.',
  ),

  // 7. Stranger awareness
  SafetyTipItem(
    category: 'Stranger awareness',
    title: 'Your Daily Safety Tip',
    message: 'Keep personal details like your home address, routine, and travel plans private from strangers.',
  ),
  SafetyTipItem(
    category: 'Stranger awareness',
    title: 'Boundary Awareness',
    message: 'You never owe anyone your personal information or time if a conversation feels uncomfortable.',
  ),
  SafetyTipItem(
    category: 'Stranger awareness',
    title: 'Stay Aware, Stay Safe',
    message: 'Verify service workers, delivery personnel, or technicians before opening your door.',
  ),
  SafetyTipItem(
    category: 'Stranger awareness',
    title: 'Your Daily Safety Tip',
    message: 'If someone seems to be following you, enter a busy shop, café, or security desk.',
  ),
  SafetyTipItem(
    category: 'Stranger awareness',
    title: 'Smart Caution',
    message: 'Use the Instant Fake Call feature if you need a polite, immediate excuse to step away.',
  ),

  // 8. Location-sharing safety
  SafetyTipItem(
    category: 'Location-sharing safety',
    title: 'Location Sharing Tip',
    message: 'Share your live journey link only with trusted people and revoke it once you arrive safely.',
  ),
  SafetyTipItem(
    category: 'Location-sharing safety',
    title: 'Your Daily Safety Tip',
    message: 'Check that your GPS accuracy is active before starting a live journey share.',
  ),
  SafetyTipItem(
    category: 'Location-sharing safety',
    title: 'Stay Aware, Stay Safe',
    message: 'Use temporary journey links instead of permanent public location sharing.',
  ),
  SafetyTipItem(
    category: 'Location-sharing safety',
    title: 'Smart Sharing',
    message: 'End your shared journey when you reach your destination so contacts know you are safe.',
  ),
  SafetyTipItem(
    category: 'Location-sharing safety',
    title: 'Your Daily Safety Tip',
    message: 'Keep background location permission enabled for Nirbhay so live tracking works if your screen locks.',
  ),

  // 9. Self-protection awareness
  SafetyTipItem(
    category: 'Self-protection awareness',
    title: 'Your Daily Safety Tip',
    message: 'Keep a loud personal safety alarm or whistle on your keychain to draw immediate attention.',
  ),
  SafetyTipItem(
    category: 'Self-protection awareness',
    title: 'Self-Protection Tip',
    message: 'Use a firm, clear voice to set boundaries and attract nearby bystanders if needed.',
  ),
  SafetyTipItem(
    category: 'Self-protection awareness',
    title: 'Stay Aware, Stay Safe',
    message: 'Remember that creating distance and reaching safety is always the top priority.',
  ),
  SafetyTipItem(
    category: 'Self-protection awareness',
    title: 'Awareness Tip',
    message: 'Wear comfortable footwear when walking long distances or commuting late.',
  ),
  SafetyTipItem(
    category: 'Self-protection awareness',
    title: 'Your Daily Safety Tip',
    message: 'Keep one hand free whenever possible while carrying bags or groceries.',
  ),

  // 10. Emergency contact preparedness
  SafetyTipItem(
    category: 'Emergency contact preparedness',
    title: 'Emergency Contact Tip',
    message: 'Review your Nirbhay emergency contacts monthly to ensure phone numbers are up to date.',
  ),
  SafetyTipItem(
    category: 'Emergency contact preparedness',
    title: 'Stay Aware, Stay Safe',
    message: 'Let your emergency contacts know they are listed so they recognize Nirbhay alerts immediately.',
  ),
  SafetyTipItem(
    category: 'Emergency contact preparedness',
    title: 'Your Daily Safety Tip',
    message: 'Add at least two contacts in different locations so someone is likely available to respond.',
  ),
  SafetyTipItem(
    category: 'Emergency contact preparedness',
    title: 'Quick Check',
    message: 'Test your local emergency helpline numbers and keep them saved in your phone favorites.',
  ),
  SafetyTipItem(
    category: 'Emergency contact preparedness',
    title: 'Your Daily Safety Tip',
    message: 'Agree on a simple code word with close family or friends to signal you need a call or pickup.',
  ),
];
