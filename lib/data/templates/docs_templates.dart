class DocsTemplate {
  final String key;
  final String title;
  final List<Map<String, dynamic>> deltaJson;

  const DocsTemplate({
    required this.key,
    required this.title,
    required this.deltaJson,
  });
}

class DocsTemplates {
  static const blank = DocsTemplate(
    key: 'BLANK',
    title: 'Untitled Document',
    deltaJson: [
      {'insert': '\n'}
    ],
  );

  static const meetingNotes = DocsTemplate(
    key: 'MEETING NOTES',
    title: 'Meeting Notes',
    deltaJson: [
      {
        'insert': 'Meeting Notes\n',
        'attributes': {'header': 1}
      },
      {'insert': 'Date: \n'},
      {'insert': 'Attendees: \n\n'},
      {
        'insert': 'Agenda\n',
        'attributes': {'header': 2}
      },
      {'insert': 'Topic 1\n', 'attributes': {'list': 'bullet'}},
      {'insert': 'Topic 2\n', 'attributes': {'list': 'bullet'}},
      {'insert': '\n'},
      {
        'insert': 'Action Items\n',
        'attributes': {'header': 2}
      },
      {'insert': 'Owner and due date\n', 'attributes': {'list': 'unchecked'}},
      {'insert': 'Owner and due date\n', 'attributes': {'list': 'unchecked'}},
    ],
  );

  static const projectBrief = DocsTemplate(
    key: 'PROJECT BRIEF',
    title: 'Project Brief',
    deltaJson: [
      {
        'insert': 'Project Brief\n',
        'attributes': {'header': 1}
      },
      {
        'insert': 'Overview\n',
        'attributes': {'header': 2}
      },
      {'insert': 'Summarize the project in 2-3 lines.\n\n'},
      {
        'insert': 'Goals\n',
        'attributes': {'header': 2}
      },
      {'insert': 'Primary goal\n', 'attributes': {'list': 'bullet'}},
      {'insert': 'Secondary goal\n', 'attributes': {'list': 'bullet'}},
      {'insert': '\n'},
      {
        'insert': 'Timeline\n',
        'attributes': {'header': 2}
      },
      {'insert': 'Milestone 1\n', 'attributes': {'list': 'bullet'}},
      {'insert': 'Milestone 2\n', 'attributes': {'list': 'bullet'}},
      {'insert': '\n'},
      {
        'insert': 'Team\n',
        'attributes': {'header': 2}
      },
      {'insert': 'Name - Role\n'},
      {'insert': '\n'},
    ],
  );

  static const resume = DocsTemplate(
    key: 'RESUME',
    title: 'Resume',
    deltaJson: [
      {
        'insert': 'Your Name\n',
        'attributes': {'header': 1}
      },
      {'insert': 'City, Country | email@example.com | +91-00000-00000\n\n'},
      {
        'insert': 'Experience\n',
        'attributes': {'header': 2}
      },
      {'insert': 'Company - Role (Year to Year)\n'},
      {'insert': 'Achievement or impact\n', 'attributes': {'list': 'bullet'}},
      {'insert': '\n'},
      {
        'insert': 'Education\n',
        'attributes': {'header': 2}
      },
      {'insert': 'Institution - Degree (Year)\n\n'},
      {
        'insert': 'Skills\n',
        'attributes': {'header': 2}
      },
      {'insert': 'Skill 1, Skill 2, Skill 3\n'},
      {'insert': '\n'},
    ],
  );

  static const letter = DocsTemplate(
    key: 'LETTER',
    title: 'Letter',
    deltaJson: [
      {'insert': 'Date: \n\n'},
      {'insert': 'To,\nName\nOrganization\n\n'},
      {
        'insert': 'Subject: ',
        'attributes': {'bold': true}
      },
      {'insert': 'Your subject here\n\n'},
      {'insert': 'Dear Sir/Madam,\n\n'},
      {'insert': 'Write your letter body here.\n\n'},
      {'insert': 'Sincerely,\nYour Name\n'},
      {'insert': '\n'},
    ],
  );

  static const all = [
    blank,
    meetingNotes,
    projectBrief,
    resume,
    letter,
  ];

  static DocsTemplate byKey(String? key) {
    if (key == null || key.isEmpty) return blank;
    final normalized = key.trim().toUpperCase();
    for (final template in all) {
      if (template.key == normalized) return template;
    }
    return blank;
  }
}
