// Building names and positions come from OpenStreetMap. The route from SEES cabin comes from
// the sample in lib/core/util/strings.dart. Anything marked `sample` is made up for this prototype.
const PLACES = [
  { id: 'civil-office', name: 'Civil Engineering staff office', aka: ['civil office'], building: 'Civil Engineering building',
    faculty: 'Engineering', dept: 'Civil Engineering', x: 1664, y: 420, sample: true, routes: [
    { from: 'SEES cabin', steps: [
      { turn: 'straight', m: 40, text: 'Walk past the garden on your left, into the Electrical Engineering passage' },
      { turn: 'left', m: 50, text: 'Turn left and keep walking' },
      { turn: 'slight-right', m: 10, text: 'Bear slightly right' },
      { turn: 'right', m: 25, text: 'Turn right and walk past ELT' },
      { turn: 'left', m: 5, text: 'Turn left and walk straight' },
      { turn: 'right', m: 10, text: 'Turn right, towards the Civil Engineering building' },
      { turn: 'left', m: 5, text: 'Turn left' },
      { turn: 'right', m: 1, text: 'Turn right to the stairs, then go through the gate beside them' },
      { turn: 'left', m: 0, text: 'It is the first door on your left' } ] },
    { from: 'Civil Engineering entrance', sample: true, steps: [
      { turn: 'straight', m: 10, text: 'Go through the main entrance' },
      { turn: 'left', m: 0, text: 'It is the first door on your left' } ] } ] },
  { id: 'elt', name: 'ELT', aka: ['electrical lecture theatre'], building: 'Electrical Engineering', faculty: 'Engineering', dept: 'Electrical Engineering', x: 1690, y: 450, sample: true },
  { id: 'architecture', name: 'Department of Architecture', faculty: 'Environmental Sciences', dept: 'Architecture', x: 1719, y: 365 },
  { id: 'env', name: 'Faculty of Environmental Sciences', aka: ['fes'], faculty: 'Environmental Sciences', dept: 'Faculty office', x: 296, y: 410 },
  { id: 'arts', name: 'Faculty of Arts', faculty: 'Arts', dept: 'Faculty office', x: 1473, y: 387 },
  { id: 'creative', name: 'Department of Creative Arts', faculty: 'Arts', dept: 'Creative Arts', x: 689, y: 819 },
  { id: 'social', name: 'Faculty of Social Sciences', aka: ['fss'], faculty: 'Social Sciences', dept: 'Faculty office', x: 716, y: 625 },
  { id: 'masscom', name: 'Department of Mass Communication', aka: ['mass comm', 'masscom'], faculty: 'Social Sciences', dept: 'Mass Communication', x: 1361, y: 371 },
  { id: 'science', name: 'Faculty of Science', faculty: 'Science', dept: 'Faculty office', x: 1634, y: 702 },
  { id: 'law', name: 'Faculty of Law', faculty: 'Law', dept: 'Faculty office', x: 1590, y: 119 },
  { id: 'education', name: 'Faculty of Education', faculty: 'Education', dept: 'Faculty office', x: 144, y: 577 },
  { id: 'management', name: 'Faculty of Management Sciences', faculty: 'Management Sciences', dept: 'Faculty office', x: 1657, y: 101 },
  { id: 'library', name: 'Main Library', aka: ['unilag library'], faculty: 'Around campus', dept: 'Study and services', x: 1682, y: 165 },
  { id: 'senate', name: 'Senate Building', faculty: 'Around campus', dept: 'Study and services', x: 1570, y: 236 },
  { id: 'auditorium', name: 'Main Auditorium', faculty: 'Around campus', dept: 'Study and services', x: 1642, y: 266 },
  { id: 'cits', name: 'Centre for Information Technology and Systems', aka: ['cits'], faculty: 'Around campus', dept: 'Study and services', x: 1209, y: 375 },
  { id: 'medical', name: 'Medical Centre', aka: ['health centre', 'clinic'], faculty: 'Around campus', dept: 'Study and services', x: 1305, y: 760 },
  { id: 'shuttle', name: 'Shuttle Bus Station', aka: ['bus park'], faculty: 'Around campus', dept: 'Study and services', x: 1128, y: 349 },
  { id: 'moremi', name: 'Moremi Hall', faculty: 'Around campus', dept: 'Halls', x: 1346, y: 452 },
  { id: 'jaja', name: 'King Jaja Hall', faculty: 'Around campus', dept: 'Halls', x: 1486, y: 593 },
  { id: 'mph', name: 'Multipurpose Hall', faculty: 'Around campus', dept: 'Halls', x: 305, y: 538 },
];
