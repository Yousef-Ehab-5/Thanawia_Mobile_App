import { C, darkBg, phone, phoneFilters, phoneHeight, card } from "../kit.mjs";

const RS = "03_mobile_experience/raw_screenshots/";
const SHOT = {
  splash: ["01_splash_screen.png", "Splash"],
  signin: ["02_sign_in.png", "Sign in"],
  create: ["03_create_account.png", "Create account"],
  forgot: ["04_forgot_password.png", "Forgot password"],
  home: ["05_home.png", "Home"],
  explore: ["06_explore.png", "Explore teachers"],
  filters: ["07_subject_filters.png", "Subject filters"],
  teacher: ["08_teacher_profile.png", "Teacher profile"],
  teacherClasses: ["08b_teacher_classes.png", "Classes and prices"],
  centers: ["10_educational_centers.png", "Centers"],
  center: ["11_center_details.png", "Center profile"],
  branch: ["12_branch_details.png", "Choose a branch"],
  packages: ["13c_package_selected.png", "Booking packages"],
  registration: ["14b_registration_form.png", "Annual registration"],
  review: ["15_booking_review.png", "Review booking"],
  requested: ["16_booking_status.png", "Booking requested"],
  schedule: ["17_schedule.png", "Schedule"],
  notifications: ["18_notifications.png", "Notifications"],
  profile: ["19_profile.png", "Profile"],
  settings: ["20_account_settings.png", "Study preferences"],
  ticket: ["22_ticket.png", "My ticket"],
};

// ------------------------------------------------------ individual mockups
const mockups = Object.entries(SHOT).map(([id, [file, label]]) => {
  const w = 460, pad = 44, h = phoneHeight(w);
  return {
    id: `mockup_${id}`, out: `03_mobile_experience/device_mockups/${String(Object.keys(SHOT).indexOf(id) + 1).padStart(2, "0")}_${id}`,
    w: w + pad * 2, h: Math.round(h + pad * 2), transparent: true, pngWidth: (w + pad * 2) * 2,
    build: (s) => { phoneFilters(s); phone(s, pad, pad, w, RS + file); },
  };
});

// ---------------------------------------------------------------- showcases
function showcase(title, kicker, caption, keys) {
  return (s) => {
    darkBg(s);
    phoneFilters(s);
    s.symbol(56, 40, 30, "dark");
    s.text(112, 48, kicker, { size: 12.5, weight: 500, fill: C.nile300, ls: 1.6 });
    s.text(112, 78, title, { size: 26, weight: 600 });
    s.text(112, 100, caption, { size: 13, fill: C.navy300 });
    const w = 280, n = keys.length, gap = (1600 - 112 - n * w) / (n - 1);
    keys.forEach((k, i) => {
      const x = 56 + i * (w + gap), y = 150;
      phone(s, x, y, w, RS + SHOT[k][0]);
      s.text(x + w / 2, y + phoneHeight(w) + 30, SHOT[k][1], { size: 14, weight: 500, anchor: "middle", fill: C.navy100 });
    });
    s.text(56, 884, "Screens captured from the running Android app (demo-data build). Demo content is labelled in the app; nothing here is real.", { size: 11, fill: C.navy400 });
  };
}
const show = [
  ["authentication_showcase", "ACCOUNTS", "Welcome, sign in and recover", "Splash, sign in, create account and password reset", ["splash", "signin", "create", "forgot"]],
  ["discovery_showcase", "DISCOVERY", "Find teachers by subject, grade and area", "Home, Explore, filters and the centers list", ["home", "explore", "filters", "centers"]],
  ["teacher_and_center_showcase", "TEACHERS AND CENTERS", "Compare teachers, centers and branches", "Teacher profile, classes and prices, center profile, branch chooser", ["teacher", "teacherClasses", "center", "branch"]],
  ["registration_and_booking_showcase", "REGISTER AND BOOK", "Register once a year, then book a package", "Packages, annual registration, booking review and the pending request", ["packages", "registration", "review", "requested"]],
  ["schedule_and_profile_showcase", "AFTER BOOKING", "Schedule, notifications, ticket and profile", "Confirmed lectures, in-app notifications, a QR ticket and the profile", ["schedule", "notifications", "ticket", "profile"]],
].map(([id, kicker, title, caption, keys]) => ({
  id, out: `03_mobile_experience/showcases/${id}`, w: 1600, h: 900, build: showcase(title, kicker, caption, keys),
}));

// ------------------------------------------------------------------- hero
function hero(s) {
  darkBg(s);
  phoneFilters(s);
  s.symbol(64, 52, 40, "dark");
  s.wordmark(64 + s.symbolWidth(40) + 18, 58, 30, "white");
  s.text(64, 128, "The real student app,", { size: 34, weight: 600 });
  s.text(64, 168, "from discovery to a seat.", { size: 34, weight: 600, fill: C.nile300 });
  s.text(64, 200, "Home · Explore · Teacher · Booking · Schedule. Captured on Android with demo data.", { size: 14, fill: C.navy300 });
  const items = [["home", 250, 322, 0], ["explore", 250, 404, 0], ["teacher", 330, 470, 0], ["review", 250, 548, 0], ["schedule", 250, 630, 0]];
  const w = [250, 266, 316, 266, 250], xs = [66, 360, 674, 1020, 1300];
  const keys = ["home", "explore", "teacher", "review", "schedule"];
  const ys = [262, 232, 196, 232, 262];
  keys.forEach((k, i) => phone(s, xs[i], ys[i], w[i], RS + SHOT[k][0]));
}
const heroEntry = { id: "mobile_experience_hero", out: "03_mobile_experience/showcases/mobile_experience_hero", w: 1600, h: 900, pngWidth: 2560, build: hero };

export default [...mockups, ...show, heroEntry];
