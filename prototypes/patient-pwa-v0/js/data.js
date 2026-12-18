// All clinic content lives here so it can be updated without touching app logic.
window.CIMHANS = {
  clinic: {
    name: "CIMHANS",
    fullName: "Cognizance Institute of Mental Health and Neurosciences",
    tagline: "Child Development Center & Psychology Clinic, Nizampet",
    mission:
      "To make mental healthcare in India accessible, ethical, empowering, and stigma-free.",
    phone: "+919515690010",
    phoneDisplay: "+91 95156 90010",
    email: "cognizance.guru@gmail.com",
    website: "https://cimhans.com/",
    address:
      "Plot No 20, AS Raju Nagar, High Tension Line Road, Nizampet Main Rd, Prashant Nagar Colony, Kukatpally, Hyderabad, Telangana 500085",
    mapsUrl: "https://www.google.com/maps/search/?api=1&query=17.5064531,78.3838336",
    languages: ["English", "Telugu", "Hindi"],
    founded: 2018,
    // Hours in IST. day: 0 = Sunday ... 6 = Saturday. null = closed.
    hours: {
      0: null,
      1: [9, 18],
      2: [9, 18],
      3: [9, 18],
      4: [9, 18],
      5: [9, 18],
      6: [9, 16],
    },
    hoursText: [
      ["Monday – Friday", "9:00 AM – 6:00 PM"],
      ["Saturday", "9:00 AM – 4:00 PM"],
      ["Sunday", "Closed"],
    ],
  },

  leaders: [
    {
      name: "Dr. Guru Prasanna Lakshmi Immadi",
      role: "Founder & Chief Clinical Psychologist",
      bio: "15+ years of clinical experience in child development, trauma therapy and mental health education. Leads clinical innovation, supervision and therapist training.",
    },
    {
      name: "Mr. Nagaraju Immadi",
      role: "Co-Founder & Director",
      bio: "Leads operations, partnerships and long-term strategy.",
    },
  ],

  teamRoles: [
    "Licensed Clinical Psychologists",
    "Speech-Language Pathologists",
    "Behavioural Therapists",
    "Special Educators",
    "Rehabilitation Psychologists",
    "Occupational & Art Therapists",
    "Child Counsellors",
  ],

  divisions: [
    {
      id: "child",
      title: "Child Development Centre",
      color: "sun",
      icon: "child",
      summary:
        "For children with developmental delays, autism, ADHD, learning difficulties and emotional or behavioural concerns.",
      services: [
        {
          name: "Early Intervention (0–6 years)",
          desc: "Structured play, therapist-guided stimulation and parent coaching.",
          points: ["Delayed speech or communication", "Attention, learning and motor skills", "Social and emotional development"],
        },
        {
          name: "Speech & Language Therapy",
          desc: "Delivered by certified speech-language pathologists.",
          points: ["Late talking", "Articulation, fluency and clarity", "Understanding and expressing language", "Autism-related communication", "Feeding and oral-motor coordination"],
        },
        {
          name: "Behaviour Therapy & Emotional Regulation",
          desc: "CBT, behavioural play therapy and parent behaviour training.",
          points: ["Tantrums, meltdowns, aggression", "Sleep issues and screen dependency", "Impulsivity and emotional outbursts", "School refusal and anxiety", "Parent–child stress"],
        },
        {
          name: "Occupational Therapy & Sensory Integration",
          desc: "Includes an on-site sensory gym.",
          points: ["Daily living skills (dressing, eating)", "Hand function and handwriting readiness", "Sensory over- or under-sensitivity", "Balance, coordination and posture"],
        },
        {
          name: "Remedial Education & Learning Support",
          desc: "Individual plans from special educators.",
          points: ["Dyslexia, dysgraphia, dyscalculia", "Reading, writing and maths difficulties", "Comprehension and attention", "ADHD-related academic struggles"],
        },
        {
          name: "Play, Art & Music Therapy",
          desc: "Expressive therapies that help children communicate and heal.",
          points: ["Non-directive play therapy", "Sand tray and symbolic play", "Drawing, painting and clay", "Music and movement sessions"],
        },
        {
          name: "Brain Gym & Social Skills Groups",
          desc: "Small groups that build focus and friendship skills.",
          points: ["Attention span and academic focus", "Eye contact and turn-taking", "Recognising emotions", "Conversation and group play"],
        },
        {
          name: "Parent–Child Interaction Therapy (PCIT)",
          desc: "Real-time coaching for parents while they play with their child.",
          points: ["Fewer tantrums and less aggression", "Stronger, positive parenting"],
        },
        {
          name: "Body Safety & Personal Boundaries",
          desc: "Trauma-informed prevention education, with parallel parent sessions.",
          points: ["Safe and unsafe touch", "Consent and saying “no”", "Warning signs and asking for help"],
        },
      ],
    },
    {
      id: "psych",
      title: "Psychology & Memory Clinic",
      color: "sea",
      icon: "mind",
      summary:
        "Therapy and assessment for teens, adults, couples, families and older adults.",
      services: [
        {
          name: "Individual Therapy & Counselling",
          desc: "CBT, DBT, mindfulness, trauma-focused and integrative approaches.",
          points: ["Depression, anxiety and panic", "PTSD and complex trauma", "Self-esteem, guilt and grief", "Phobias and OCD", "Life transitions and career anxiety"],
        },
        {
          name: "Couples & Marital Therapy",
          desc: "Support at every stage of a relationship.",
          points: ["Pre-marital counselling", "Conflict and communication breakdown", "Parenting disagreements", "Infidelity, separation and divorce support"],
        },
        {
          name: "Family Counselling & Parenting Support",
          desc: "Helping the whole family work together.",
          points: ["Parent–child conflict and sibling rivalry", "Blended families", "Raising neurodivergent children", "Caregiver stress"],
        },
        {
          name: "Addiction Recovery",
          desc: "Motivational interviewing, relapse prevention and family therapy.",
          points: ["Alcohol, nicotine and substances", "Phone, internet and gaming", "Gambling", "Food-related compulsions"],
        },
        {
          name: "Memory Clinic & Geriatric Psychology",
          desc: "For older adults and the families who care for them.",
          points: ["Forgetfulness and confusion", "Suspected or diagnosed dementia", "Memory stimulation and cognitive rehab", "Family counselling on dementia care"],
        },
        {
          name: "Trauma Therapy & Crisis Intervention",
          desc: "TF-CBT, grounding, inner-child work and body-mind therapies.",
          points: ["Abuse and relational trauma", "Accidents and traumatic loss", "Childhood neglect", "Numbness or feeling constantly on edge"],
        },
        {
          name: "Psychological Assessments",
          desc: "Clear answers to guide the right care.",
          points: ["Depression, anxiety and OCD screening", "Personality and emotional profiles", "IQ, memory and cognitive testing", "Diagnostic clarification for referrals"],
        },
      ],
    },
    {
      id: "training",
      title: "Training & Internships",
      color: "leaf",
      icon: "book",
      summary:
        "Internships, fellowships and courses for psychology students, teachers and professionals.",
      services: [
        {
          name: "Internships & Fellowships",
          desc: "Structured, supervised clinical exposure for psychology students.",
          points: ["Hands-on case observation", "Supervision by senior clinicians"],
        },
        {
          name: "Certification Courses",
          desc: "Developmental and behavioural therapy.",
          points: ["Practical skills for working with children"],
        },
        {
          name: "School & Teacher Workshops",
          desc: "On-site or online.",
          points: ["Learning disabilities in class", "Exam stress and anti-bullying", "Body safety", "Supporting neurodiverse students"],
        },
        {
          name: "Corporate Wellness",
          desc: "For HR, L&D and CSR teams.",
          points: ["Stress and burnout prevention", "Resilience and conflict management", "Mental health first-aid for managers"],
        },
      ],
    },
    {
      id: "csr",
      title: "Research & Community",
      color: "rose",
      icon: "heart",
      summary:
        "Research in child psychology, autism and trauma, plus outreach across Telangana and Andhra Pradesh.",
      services: [
        {
          name: "Community Awareness",
          desc: "Free screenings and anti-stigma campaigns.",
          points: ["Rural and underserved outreach", "Low-resource parenting guidance", "School readiness"],
        },
        {
          name: "CSR Partnerships",
          desc: "With schools, NGOs, hospitals and government programmes.",
          points: ["School mental health programmes", "Therapy access for underserved children", "Frontline worker support"],
        },
        {
          name: "Special Training Modules",
          desc: "For groups who face high stress.",
          points: ["Police and emergency responders", "Healthcare workers", "College students", "Sports teams"],
        },
      ],
    },
  ],

  moods: [
    { v: 1, label: "Very low", emoji: "😞" },
    { v: 2, label: "Low", emoji: "🙁" },
    { v: 3, label: "Okay", emoji: "😐" },
    { v: 4, label: "Good", emoji: "🙂" },
    { v: 5, label: "Great", emoji: "😄" },
  ],

  feelings: ["Calm", "Anxious", "Sad", "Angry", "Tired", "Hopeful", "Lonely", "Grateful", "Stressed", "Content"],

  // Common milestones most children reach by each age. A screening aid only.
  milestones: [
    { age: "2 months", items: ["Smiles when you talk to them", "Holds head up when on tummy", "Makes sounds other than crying", "Looks at your face"] },
    { age: "6 months", items: ["Laughs", "Reaches for a toy they want", "Rolls from tummy to back", "Takes turns making sounds with you"] },
    { age: "9 months", items: ["Looks when you call their name", "Sits without support", "Makes sounds like “mamama” or “bababa”", "Moves things from one hand to the other"] },
    { age: "12 months", items: ["Waves bye-bye", "Calls a parent “mama”, “dada” or similar", "Pulls up to stand", "Picks up small things between thumb and finger"] },
    { age: "18 months", items: ["Says three or more words", "Points to show you something interesting", "Walks without holding on", "Follows one-step directions without gestures"] },
    { age: "2 years", items: ["Says two words together, like “more milk”", "Points to things in a book when asked", "Kicks a ball", "Notices when others are hurt or upset"] },
    { age: "3 years", items: ["Has a back-and-forth conversation", "Says their first name when asked", "Joins other children to play", "Draws a circle when shown how"] },
    { age: "4 years", items: ["Says sentences of four or more words", "Names a few colours", "Catches a large ball most of the time", "Comforts others who are hurt"] },
    { age: "5 years", items: ["Tells a story with at least two events", "Counts to 10", "Takes turns and follows rules in games", "Hops on one foot"] },
  ],

  helplines: [
    { name: "Tele-MANAS (national mental health helpline, 24×7)", number: "14416", tel: "14416" },
    { name: "Tele-MANAS toll-free", number: "1800-891-4416", tel: "18008914416" },
    { name: "Emergency services", number: "112", tel: "112" },
  ],
};
