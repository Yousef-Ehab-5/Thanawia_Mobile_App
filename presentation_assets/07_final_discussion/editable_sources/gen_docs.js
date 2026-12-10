// Generates the Markdown scripts and the Q&A from the structured content files.
const fs = require('fs'); const path = require('path');
const ROOT = path.resolve(__dirname, '..');
const en = require('./content_en'); const ar = require('./content_ar'); const QA = require('./qa');
const mm = (s) => `${Math.floor(s / 60)}:${String(s % 60).padStart(2, '0')}`;
const out = (rel, text) => { const p = path.join(ROOT, rel); fs.mkdirSync(path.dirname(p), { recursive: true }); fs.writeFileSync(p, text, 'utf8'); console.log('wrote', rel); };

// ---------------- English script
{
  const total = en.reduce((a, s) => a + s.secs, 0);
  let t = `# Thanawia: English presentation script\n\nPresenter: Yousef Ehab Disoki. Total speaking time for the 12 main slides: about ${mm(total)} (before the live demo).\n\nSpeak slowly and look at the instructor, not the slide. The script is a guide: say it in your own words. Facts that must stay exact are marked **(exact)**.\n\n`;
  en.forEach((s) => {
    t += `---\n\n## Slide ${String(s.n).padStart(2, '0')}: ${s.title}\n\n**Duration:** about ${mm(s.secs)}\n\n### Suggested script\n\n`;
    s.script.forEach((p) => { t += `${p}\n\n`; });
    t += `### Main talking points\n\n${s.points.map((p) => `- ${p}`).join('\n')}\n\n### Transition\n\n> ${s.transition}\n\n### If the instructor interrupts\n\n**Question:** ${s.q}\n\n**Suggested response:** ${s.a}\n\n`;
  });
  t += `---\n\n## Facts that must stay exact\n\n- Hosted backend: a Supabase **development** project; migration history lists 1 to 54 (checked read-only on 9 Dec 2026); migration 55 (booking packages) is local only.\n- Tests run on 9 Dec 2026: 2,339 Flutter tests passed across five suites, 65 skipped, 0 failed; \`flutter analyze\` reported no issues on the student app.\n- 59 tables in the public schema, Row Level Security enabled on all.\n- Real bookings are disabled; no production project, store release or online payment exists.\n- Demo teachers and centers shown in the screenshots are fictional and labelled Demo.\n`;
  out('speaker_notes/presentation_script_en.md', t);
}

// ---------------- Arabic script
{
  let t = `# سكريبت العرض بالعربي (مصري)\n\nالمقدّم: يوسف إيهاب دسوقي.\n\nالمصطلحات التقنية (زي Flutter و RLS و Notifier) سايبها بالإنجليزي لأن ده اللي الدكتور هيسمعه ويسأل عنه. الهدف مش الحفظ، الهدف إنك تفهم كل حاجة وتشرحها بكلامك.\n\n`;
  ar.forEach((s) => {
    t += `---\n\n## شريحة ${String(s.n).padStart(2, '0')}: ${s.title}\n\n### إيه اللي تقوله\n\n`;
    s.script.forEach((p) => { t += `${p}\n\n`; });
    t += `### فهم أعمق (علشان تفهم مش بس تحفظ)\n\n${s.explain.map((p) => `- ${p}`).join('\n')}\n\n### لو الدكتور قاطعك\n\n**السؤال:** ${s.q}\n\n**الإجابة:** ${s.a}\n\n`;
  });
  t += `---\n\n## ملحوظات مهمة قبل العرض\n\n- متقولش حاجة مش موجودة: مفيش دفع أونلاين، ومفيش push notifications، ومفيش نشر على المتاجر، والحجز الحقيقي مقفول.\n- لو سألك الدكتور عن حاجة مش متأكد منها، قول "ده مش متأكد منه دلوقتي وهراجعه في الكود" بدل ما تخمّن.\n- البيانات التجريبية (المدرسين والسناتر في الصور) كلها وهمية ومكتوب عليها Demo.\n`;
  out('speaker_notes/presentation_script_ar.md', t);
}

// ---------------- Q&A
{
  const cats = [...new Set(QA.map((q) => q.c))];
  let t = `# Technical questions and answers (${QA.length} questions)\n\nAnswers are grounded in the Thanawia repository, migrations and tests as of 9 Dec 2026. Where the project has no evidence, the answer says so instead of guessing. Paths are relative to the repository root.\n\nEach entry has: difficulty, short answer, detailed explanation, evidence, a possible follow-up, and a common wrong answer to avoid.\n\n## Contents\n\n${cats.map((c, i) => `${i + 1}. ${c} (${QA.filter((q) => q.c === c).length})`).join('\n')}\n\n`;
  let n = 0;
  cats.forEach((c) => {
    t += `---\n\n## ${c}\n\n`;
    QA.filter((q) => q.c === c).forEach((q) => {
      n++;
      t += `### Q${n}. ${q.q}\n\n- **Difficulty:** ${q.d}\n- **Short answer:** ${q.s}\n- **Detailed explanation:** ${q.e}\n- **Project evidence:** \`${q.ev}\`\n- **Possible follow-up:** ${q.f}\n- **Common wrong answer to avoid:** ${q.w}\n\n`;
    });
  });
  out('discussion_preparation/technical_questions_and_answers.md', t);
  console.log('questions:', QA.length);
}
