'use strict';
// Invented sample data. Text is [English, Arabic]. Amounts are in USD.
// Field names follow lib/models/. Days are offsets from the real today.

const LABELS = {
  // navigation and shared
  today: ['Today', 'اليوم'], tasks: ['Tasks', 'المهام'], projects: ['Projects', 'المشاريع'],
  money: ['Money', 'المال'], more: ['More', 'المزيد'], add: ['Add', 'إضافة'],
  save: ['Save', 'حفظ'], create: ['Create', 'إنشاء'], cancel: ['Cancel', 'إلغاء'], edit: ['Edit', 'تعديل'],
  delete: ['Delete', 'حذف'], close: ['Close', 'إغلاق'], back: ['Back', 'رجوع'], undo: ['Undo', 'تراجع'],
  find: ['Search', 'بحث'],
  search: ['Search tasks and projects', 'ابحث في المهام والمشاريع'], noResults: ['Nothing matches', 'لا توجد نتائج'],
  noResultsHint: ['Try another word, or clear the filters.', 'جرّب كلمة أخرى أو امسح عوامل التصفية.'],
  clearFilters: ['Clear filters', 'مسح عوامل التصفية'], hideAmounts: ['Hide amounts', 'إخفاء المبالغ'], showAmounts: ['Show amounts', 'إظهار المبالغ'],
  skip: ['Skip to content', 'انتقل إلى المحتوى'], all: ['All', 'الكل'], none: ['None', 'لا شيء'], seeAll: ['See all', 'عرض الكل'],
  // today
  running: ['Timer running', 'المؤقت يعمل'], nextUp: ['Next up', 'التالي'], paused: ['Paused', 'متوقف مؤقتًا'],
  startTimer: ['Start timer', 'بدء المؤقت'], pause: ['Pause', 'إيقاف مؤقت'], markDone: ['Mark done', 'تحديد كمكتملة'], reopen: ['Reopen', 'إعادة فتح'],
  earned: ['earned so far', 'المكتسب حتى الآن'], perHour: ['an hour', 'في الساعة'], overEstimate: ['over the estimate', 'فوق التقدير'],
  leftOfEstimate: ['left of the estimate', 'متبقٍ من التقدير'], overdue: ['Overdue', 'متأخرة'], finished: ['Finished', 'مكتملة'],
  dueThisDay: ['Due this day', 'مستحقة في هذا اليوم'], meetings: ['Meetings', 'الاجتماعات'], noMeetings: ['No meetings', 'لا توجد اجتماعات'],
  thisWeek: ['This week', 'هذا الأسبوع'], prevWeek: ['Previous week', 'الأسبوع السابق'], nextWeek: ['Next week', 'الأسبوع التالي'],
  awaiting: ['Awaiting payment', 'بانتظار الدفع'], awaitingHint: ['Finished tasks with a price wait here until you mark them paid.', 'تنتظر هنا المهام المكتملة التي لها سعر حتى تحددها كمدفوعة.'],
  markPaid: ['Mark paid', 'تحديد كمدفوع'], stickyNotes: ['Sticky notes', 'ملاحظات لاصقة'], addNote: ['Add note', 'أضف ملاحظة'], editNote: ['Edit note', 'تعديل الملاحظة'],
  noteText: ['Note', 'الملاحظة'], stickyHint: ['Pin anything you need: tasks, ideas, reminders.', 'ثبّت ما تحتاجه: مهام، أفكار، تذكيرات.'],
  emptyDay: ['Nothing planned for this day', 'لا شيء مخطط لهذا اليوم'], emptyDayHint: ['Add a task, or pick another day.', 'أضف مهمة أو اختر يومًا آخر.'],
  allDone: ['Everything for today is done', 'أنجزت كل ما لديك اليوم'], allDoneHint: ['Add a task, or start one from a project.', 'أضف مهمة أو ابدأ واحدة من مشروع.'],
  allTasks: ['All tasks', 'كل المهام'], backToday: ['Back to today', 'العودة إلى اليوم'],
  // tasks
  list: ['List', 'قائمة'], board: ['Board', 'لوحة'], calendar: ['Calendar', 'تقويم'], toDo: ['To Do', 'للإنجاز'], inProgress: ['In Progress', 'قيد التنفيذ'], done: ['Done', 'تم'],
  upcoming: ['Upcoming', 'القادمة'], noDueDate: ['No due date', 'بدون تاريخ استحقاق'], moveTo: ['Move to', 'نقل إلى'], emptyColumn: ['No tasks here', 'لا توجد مهام هنا'],
  openWork: ['Open work by project', 'العمل المفتوح حسب المشروع'], hoursLeft: ['left', 'متبقية'], tapTask: ['Select a task to see its details here.', 'اختر مهمة لعرض تفاصيلها هنا.'],
  prevMonth: ['Previous month', 'الشهر السابق'], nextMonth: ['Next month', 'الشهر التالي'],
  status: ['Status', 'الحالة'], due: ['Due', 'الاستحقاق'], timeSpent: ['Time spent', 'الوقت المستغرق'], cost: ['Cost', 'التكلفة'], type: ['Type', 'النوع'], assignees: ['Assignees', 'المكلفون'],
  subtasks: ['Subtasks', 'المهام الفرعية'], details: ['Details', 'التفاصيل'], paid: ['Paid', 'مدفوع'], unpaid: ['Unpaid', 'غير مدفوع'], openProject: ['Open project', 'فتح المشروع'],
  newFeature: ['New Feature', 'ميزة جديدة'], bug: ['Bug', 'خلل'], enhancement: ['Enhancement', 'تحسين'], meeting: ['Meeting', 'اجتماع'], notSet: ['Not set', 'غير محدد'],
  // projects
  active: ['Active', 'نشط'], completed: ['Completed', 'مكتمل'], deadlines: ['Deadlines in the next 30 days', 'المواعيد النهائية خلال 30 يومًا'],
  searchProjects: ['Search projects', 'البحث في المشاريع'], newProject: ['New project', 'مشروع جديد'], tasksDone: ['tasks done', 'مهام مكتملة'],
  open: ['Open', 'مفتوحة'], totalCost: ['Total cost', 'التكلفة الإجمالية'], members: ['Members', 'الأعضاء'], timeByTask: ['Time against estimate', 'الوقت مقابل التقدير'],
  invoice: ['Invoice', 'الفاتورة'], invoiceFor: ['Invoice for', 'فاتورة إلى'], print: ['Print', 'طباعة'], share: ['Share', 'مشاركة'], savePdf: ['Save as PDF', 'حفظ PDF'],
  about: ['About', 'نبذة'], noTasks: ['No tasks yet', 'لا توجد مهام حتى الآن'], noTasksHint: ['Add the first task to start tracking time and cost.', 'أضف أول مهمة لبدء تتبع الوقت والتكلفة.'], remaining: ['Remaining', 'المتبقي'],
  // money
  netBalance: ['Net balance this month', 'صافي الرصيد هذا الشهر'], income: ['Income', 'الدخل'], expenses: ['Expenses', 'المصروفات'], lastSix: ['Income and expenses, last 6 months', 'الدخل والمصروفات، آخر 6 أشهر'],
  month: ['Month', 'الشهر'], net: ['Net', 'الصافي'], showTable: ['Show as table', 'عرض كجدول'], thisMonth: ['this month', 'هذا الشهر'], wallets: ['Wallets', 'المحافظ'], rates: ['Exchange rates', 'أسعار الصرف'],
  ratesNote: ['Sample daily reference rates', 'أسعار مرجعية يومية تجريبية'], byCategory: ['By category', 'حسب الفئة'], receivedIn: ['Where did the money arrive?', 'أين وصل المبلغ؟'],
  noRecords: ['No records yet', 'لا توجد سجلات بعد'], fromTask: ['From a paid task', 'من مهمة مدفوعة'], amountsHidden: ['Amounts are hidden', 'المبالغ مخفية'], total: ['Total', 'الإجمالي'],
  // more
  walletsSub: ['Balances and payment methods', 'الأرصدة وطرق الدفع'], categories: ['Categories', 'الفئات'], categoriesSub: ['For income and expenses', 'للدخل والمصروفات'],
  archive: ['Task archive', 'أرشيف المهام'], archiveSub: ['Finished and paid work', 'الأعمال المكتملة والمدفوعة'], restore: ['Restore', 'استعادة'], archiveAction: ['Archive', 'أرشفة'], noArchive: ['No archived tasks yet', 'لا توجد مهام مؤرشفة بعد'],
  account: ['Account and sync', 'الحساب والمزامنة'], accountSub: ['Working on this device', 'العمل على هذا الجهاز'], accountText: ['An account is optional. Without one, your data stays on this device.', 'الحساب اختياري. بدون حساب تبقى بياناتك على هذا الجهاز.'],
  signIn: ['Sign in', 'تسجيل الدخول'], createAccount: ['Create account', 'إنشاء حساب'], settings: ['Settings', 'الإعدادات'], settingsSub: ['Language, currency, reminders and backup', 'اللغة والعملة والتذكيرات والنسخ الاحتياطي'],
  general: ['General', 'عام'], language: ['Language', 'اللغة'], darkMode: ['Dark mode', 'الوضع الداكن'], currency: ['Currency', 'العملة'], hourCost: ['Hour cost', 'تكلفة الساعة'],
  privacy: ['Privacy', 'الخصوصية'], lockApp: ['Lock app', 'قفل التطبيق'], lockSub: ['Ask for your fingerprint or PIN when opening', 'طلب البصمة أو الرمز عند الفتح'], reminders: ['Reminders', 'التذكيرات'],
  brief: ['Morning brief', 'موجز الصباح'], briefSub: ['Monday to Friday at 08:00', 'من الاثنين إلى الجمعة 08:00'], onTime: ['On-time reminders', 'تذكيرات في وقتها'], modules: ['Modules', 'الوحدات'],
  expensesModule: ['Expenses', 'المصروفات'], tasksModule: ['Task list, board and calendar', 'قائمة المهام واللوحة والتقويم'], invoices: ['Invoices', 'الفواتير'], printHour: ['Show hour cost', 'إظهار تكلفة الساعة'], printTime: ['Show task time', 'إظهار وقت المهمة'],
  data: ['Your data', 'بياناتك'], exportDb: ['Export a backup', 'تصدير نسخة احتياطية'], importDb: ['Import a backup', 'استيراد نسخة احتياطية'], resetAll: ['Delete all data', 'مسح كافة البيانات'], sampleOnly: ['Not part of this prototype', 'ليس جزءًا من هذا النموذج'],
  // forms
  addTask: ['Add task', 'إضافة مهمة'], task: ['Task', 'مهمة'], project: ['Project', 'مشروع'], expense: ['Expense', 'مصروف'], incomeOne: ['Income', 'دخل'],
  edit_task: ['Edit task', 'تعديل المهمة'], edit_meeting: ['Edit meeting', 'تعديل الاجتماع'], edit_project: ['Edit project', 'تعديل المشروع'], edit_income: ['Edit income', 'تعديل الدخل'], edit_expense: ['Edit expense', 'تعديل المصروف'],
  new_task: ['New task', 'مهمة جديدة'], new_meeting: ['New meeting', 'اجتماع جديد'], new_project: ['New project', 'مشروع جديد'], new_income: ['New income', 'دخل جديد'], new_expense: ['New expense', 'مصروف جديد'],
  taskName: ['Task name', 'اسم المهمة'], meetingName: ['Meeting name', 'اسم الاجتماع'], projectName: ['Project name', 'اسم المشروع'], titleField: ['Title', 'العنوان'], customer: ['Customer', 'العميل'], endDate: ['End date', 'تاريخ الانتهاء'],
  date: ['Date', 'التاريخ'], time: ['Time', 'الوقت'], amount: ['Amount', 'المبلغ'], category: ['Category', 'الفئة'], wallet: ['Wallet', 'المحفظة'], estimate: ['Estimated hours', 'الساعات المقدرة'], hourlyRate: ['Hourly rate', 'سعر الساعة'],
  moreOptions: ['Details, type and people', 'التفاصيل والنوع والأشخاص'], costHint: ['Cost is hours × rate:', 'التكلفة هي الساعات × السعر:'], speak: ['Speak instead', 'أضف بالصوت'], listening: ['Listening', 'جارٍ الاستماع'],
  heard: ['Sample of what the app hears', 'مثال لما يسمعه التطبيق'], useThis: ['Use this', 'استخدم هذا'], colour: ['Colour', 'اللون'], cover: ['Cover icon', 'أيقونة الغلاف'],
  required: ['Fill this in to save.', 'املأ هذا الحقل للحفظ.'], discardQ: ['Discard your changes?', 'تجاهل التغييرات؟'], discard: ['Discard', 'تجاهل'], keepEditing: ['Keep editing', 'متابعة التعديل'],
  // messages
  mDone: ['Task marked done', 'تم إكمال المهمة'], mReopen: ['Task reopened', 'أعيد فتح المهمة'], mPaid: ['Marked paid and added to income', 'تم الدفع وأضيف إلى الدخل'], mSaved: ['Saved', 'تم الحفظ'], mDeleted: ['Deleted', 'تم الحذف'], mArchived: ['Task archived', 'تمت أرشفة المهمة'], mRestored: ['Task restored', 'تمت استعادة المهمة'], mUndone: ['Undone', 'تم التراجع'],
  // prototype strip
  prototype: ['Design prototype, sample data', 'نموذج تصميم ببيانات تجريبية'], phone: ['Phone', 'هاتف'], desktop: ['Desktop', 'سطح المكتب'], light: ['Light', 'فاتح'], dark: ['Dark', 'داكن'],
};

const CURRENCIES = { USD: { rate: 1, sign: '$' }, EGP: { rate: 50, sign: 'EGP' }, SAR: { rate: 3.75, sign: 'SAR' } };

const SEED = {
  projects: [
    { id: 'p1', name: ['Clinic booking app', 'تطبيق حجز عيادة'], customer: ['Nour Dental', 'عيادة نور للأسنان'], description: ['Patients book, move and confirm appointments from their phone.', 'يحجز المرضى مواعيدهم ويغيّرونها ويؤكدونها من الهاتف.'], end: 9, color: 0, icon: 'tooth', status: 'active' },
    { id: 'p2', name: ['Coffee shop website', 'موقع متجر قهوة'], customer: ['Rukn Coffee', 'قهوة ركن'], description: ['Menu, online orders and branch pages.', 'القائمة والطلب عبر الموقع وصفحات الفروع.'], end: 4, color: 1, icon: 'cup', status: 'active' },
    { id: 'p3', name: ['School portal', 'بوابة مدرسة'], customer: ['Al Amal School', 'مدرسة الأمل'], description: ['Grades, attendance and messages for parents.', 'الدرجات والحضور والرسائل لأولياء الأمور.'], end: 16, color: 2, icon: 'book', status: 'active' },
    { id: 'p4', name: ['Delivery dashboard', 'لوحة متابعة التوصيل'], customer: ['Sareea Delivery', 'سريع للتوصيل'], description: ['Live orders and drivers on one map.', 'الطلبات والسائقون على خريطة واحدة.'], end: 23, color: 3, icon: 'truck', status: 'active' },
    { id: 'p5', name: ['Photographer portfolio', 'معرض أعمال مصوّر'], customer: ['Studio Lama', 'ستوديو لمى'], description: ['A one-page gallery.', 'معرض من صفحة واحدة.'], end: -20, color: 0, icon: 'camera', status: 'completed' },
  ],
  members: [
    { id: 'm1', projectId: 'p1', name: ['Omar Said', 'عمر سعيد'], role: ['Design', 'التصميم'] },
    { id: 'm2', projectId: 'p1', name: ['Laila Adel', 'ليلى عادل'], role: ['Testing', 'الاختبار'] },
    { id: 'm3', projectId: 'p3', name: ['Karim Fathy', 'كريم فتحي'], role: ['Backend', 'الخوادم'] },
    { id: 'm4', projectId: 'p4', name: ['Mona Hassan', 'منى حسن'], role: ['Maps', 'الخرائط'] },
  ],
  // end: day offset, at: meeting time, est: estimated hours, rate: hourly rate, spent: seconds
  tasks: [
    { id: 't1', projectId: 'p1', name: ['Appointment confirmation screen', 'شاشة تأكيد الموعد'], details: ['Show the doctor, time and branch, then send a reminder the day before.', 'عرض الطبيب والوقت والفرع، ثم إرسال تذكير قبل الموعد بيوم.'], end: 0, est: 3, rate: 60, cost: 180, spent: 5050, status: 'inProgress', type: 'newFeature', people: ['m1'], sub: [[['Summary layout', 'تخطيط الملخص'], 1], [['Reminder text', 'نص التذكير'], 1], [['Error states', 'حالات الخطأ'], 0]] },
    { id: 't2', projectId: 'p2', name: ['Fix checkout on phones', 'إصلاح الدفع على الهاتف'], details: ['The pay button sits under the keyboard on small phones.', 'زر الدفع يختفي خلف لوحة المفاتيح في الهواتف الصغيرة.'], end: -2, est: 1.5, rate: 60, cost: 90, spent: 1800, status: 'inProgress', type: 'bug', people: [], sub: [] },
    { id: 't3', projectId: 'p3', name: ['Weekly planning call', 'مكالمة التخطيط الأسبوعية'], end: 0, at: '11:00', est: .5, rate: 0, cost: 0, spent: 2400, status: 'done', type: 'meeting', people: ['m3'], sub: [] },
    { id: 't4', projectId: 'p1', name: ['Review call with the clinic', 'مكالمة مراجعة مع العيادة'], details: ['Walk through the booking steps and agree the launch date.', 'مراجعة خطوات الحجز والاتفاق على موعد الإطلاق.'], end: 0, at: '15:30', est: 1, rate: 0, cost: 0, spent: 0, status: 'toDo', type: 'meeting', people: ['m1', 'm2'], sub: [] },
    { id: 't5', projectId: 'p3', name: ['Export grades report', 'تصدير تقرير الدرجات'], details: ['One PDF per class, ready to print.', 'ملف PDF لكل فصل جاهز للطباعة.'], end: 0, est: 4, rate: 60, cost: 240, spent: 0, status: 'toDo', type: 'newFeature', people: ['m3'], sub: [[['Class picker', 'اختيار الفصل'], 0], [['Print layout', 'تخطيط الطباعة'], 0]] },
    { id: 't6', projectId: 'p2', name: ['Arrange menu photos', 'ترتيب صور القائمة'], end: 0, est: 1, rate: 60, cost: 60, spent: 900, status: 'inProgress', type: 'enhancement', people: [], sub: [] },
    { id: 't7', projectId: 'p4', name: ['Map filters for drivers', 'فلاتر الخريطة للسائقين'], end: 1, est: 3, rate: 50, cost: 150, spent: 0, status: 'toDo', type: 'newFeature', people: ['m4'], sub: [] },
    { id: 't8', projectId: 'p2', name: ['Handover meeting', 'اجتماع التسليم'], end: 2, at: '12:00', est: 1, rate: 0, cost: 0, spent: 0, status: 'toDo', type: 'meeting', people: [], sub: [] },
    { id: 't9', projectId: 'p2', name: ['Page titles for search', 'عناوين الصفحات للبحث'], end: 3, est: 1, rate: 45, cost: 45, spent: 0, status: 'toDo', type: 'enhancement', people: [], sub: [] },
    { id: 't10', projectId: 'p3', name: ['Attendance import from last year’s spreadsheets', 'استيراد الحضور من جداول العام الماضي'], end: 5, est: 6, rate: 50, cost: 300, spent: 0, status: 'toDo', type: 'newFeature', people: ['m3'], sub: [] },
    { id: 't11', projectId: 'p1', name: ['Write the user guide', 'كتابة دليل الاستخدام'], end: null, est: 2, rate: 40, cost: 80, spent: 0, status: 'toDo', type: 'enhancement', people: [], sub: [] },
    { id: 't12', projectId: 'p1', name: ['Sign-in design', 'تصميم تسجيل الدخول'], end: -3, est: 4, rate: 55, cost: 220, spent: 12600, status: 'done', type: 'newFeature', people: ['m1'], sub: [] },
    { id: 't13', projectId: 'p4', name: ['Driver list', 'قائمة السائقين'], end: -1, est: 3, rate: 45, cost: 130, spent: 9000, status: 'done', type: 'newFeature', people: ['m4'], sub: [] },
    { id: 't14', projectId: 'p3', name: ['Student list', 'قائمة الطلاب'], end: -6, est: 5, rate: 62, cost: 310, spent: 18000, status: 'done', paid: true, type: 'newFeature', people: [], sub: [] },
    { id: 't15', projectId: 'p2', name: ['Home page', 'الصفحة الرئيسية'], end: -8, est: 4, rate: 65, cost: 260, spent: 14400, status: 'done', paid: true, type: 'newFeature', people: [], sub: [] },
    { id: 't16', projectId: 'p5', name: ['Gallery page', 'صفحة المعرض'], end: -21, est: 8, rate: 50, cost: 400, spent: 27000, status: 'done', paid: true, archived: true, type: 'newFeature', people: [], sub: [] },
    { id: 't17', projectId: 'p5', name: ['Contact form', 'نموذج التواصل'], end: -24, est: 2, rate: 45, cost: 90, spent: 6600, status: 'done', paid: true, archived: true, type: 'newFeature', people: [], sub: [] },
  ],
  wallets: [
    { id: 'w1', name: ['Bank account', 'الحساب البنكي'], type: 'bank', start: 2400 },
    { id: 'w2', name: ['Visa card', 'بطاقة فيزا'], type: 'visa', start: 640 },
    { id: 'w3', name: ['Cash', 'نقدًا'], type: 'cash', start: 180 },
  ],
  categories: [
    { id: 'c1', kind: 'income', name: ['Projects', 'المشاريع'], icon: 'projects' }, { id: 'c2', kind: 'income', name: ['Freelance', 'عمل حر'], icon: 'tasks' }, { id: 'c3', kind: 'income', name: ['Other', 'أخرى'], icon: 'tag' },
    { id: 'c4', kind: 'expense', name: ['Tools and software', 'الأدوات والبرامج'], icon: 'layers' }, { id: 'c5', kind: 'expense', name: ['Subscriptions', 'الاشتراكات'], icon: 'refresh' }, { id: 'c6', kind: 'expense', name: ['Office', 'المكتب'], icon: 'cup' }, { id: 'c7', kind: 'expense', name: ['Travel', 'السفر'], icon: 'truck' },
  ],
  // ago: days before today. Records are dated to the current month by the app code.
  records: [
    { id: 'r1', kind: 'income', title: ['Student list', 'قائمة الطلاب'], amount: 310, ago: 4, cat: 'c1', wallet: 'w1', taskId: 't14' },
    { id: 'r2', kind: 'income', title: ['Home page', 'الصفحة الرئيسية'], amount: 260, ago: 6, cat: 'c1', wallet: 'w2', taskId: 't15' },
    { id: 'r3', kind: 'income', title: ['Monthly support', 'دعم شهري'], amount: 400, ago: 9, cat: 'c2', wallet: 'w1' },
    { id: 'r4', kind: 'expense', title: ['Hosting', 'استضافة'], amount: 35, ago: 2, cat: 'c5', wallet: 'w2' },
    { id: 'r5', kind: 'expense', title: ['Design tool', 'أداة تصميم'], amount: 20, ago: 5, cat: 'c4', wallet: 'w2' },
    { id: 'r6', kind: 'expense', title: ['Desk lamp', 'مصباح مكتب'], amount: 48, ago: 7, cat: 'c6', wallet: 'w3' },
    { id: 'r7', kind: 'expense', title: ['Taxi to the clinic', 'تاكسي إلى العيادة'], amount: 12, ago: 8, cat: 'c7', wallet: 'w3' },
    { id: 'r8', kind: 'expense', title: ['Internet', 'إنترنت'], amount: 40, ago: 10, cat: 'c5', wallet: 'w1' },
  ],
  // the five months before this one: [income, expenses]
  past: [[720, 190], [540, 160], [880, 240], [610, 130], [930, 210]],
  notes: [
    { id: 'n1', text: ['Ask the clinic for the new logo files', 'اطلب من العيادة ملفات الشعار الجديدة'], color: 0 },
    { id: 'n2', text: ['Raise the hourly rate in January', 'ارفع سعر الساعة في يناير'], color: 1 },
    { id: 'n3', text: ['Coffee shop wants photos by Thursday', 'متجر القهوة يريد الصور قبل الخميس'], color: 2 },
  ],
};

const VOICE_SAMPLE = {
  said: ['“Booking reminders with subtasks message text, send time and opt out”', '«تذكيرات الحجز مع المهام الفرعية نص الرسالة ووقت الإرسال وإلغاء الاشتراك»'],
  name: ['Booking reminders', 'تذكيرات الحجز'],
  sub: [['Message text', 'نص الرسالة'], ['Send time', 'وقت الإرسال'], ['Opt out', 'إلغاء الاشتراك']],
};
