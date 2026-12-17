import { AssistantActionLink } from './assistant.service';

export interface MarathiFaqGuide {
  patterns: string[];
  question: string;
  answer: string;
  actions?: AssistantActionLink[];
}

export interface MarathiModuleTranslation {
  name: string;
  keywords: string[];
  overview: string;
  howToUse: string[];
  quickQuestions: string[];
  faqs: MarathiFaqGuide[];
  actions: AssistantActionLink[];
}

export const MARATHI_MODULES: Record<string, MarathiModuleTranslation> = {
  SALES: {
    name: 'सेल्स आणि मार्केटिंग / सीआरएम (Sales & CRM)',
    keywords: [
      'विक्री', 'सेल्स', 'लीड', 'कोटेशन', 'ग्राहक', 'इनव्हॉइस', 'बिल',
      'फॉलोअप', 'चौकशी', 'एक्सेल', 'sales', 'lead', 'quotation', 'crm',
    ],
    overview:
      'विक्रीचे संपूर्ण कामकाज व्यवस्थापित करा: नवीन लीड (Leads) नोंदवणे, चौकशी (Enquiry) हाताळणे, जीएसटी कोटेशन (Quotation) तयार करणे, फॉलोअप ठेवणे आणि सेल्स ऑर्डर व बिल (Invoice) बनवणे.',
    howToUse: [
      'डॅशबोर्ड किंवा डाव्या मेनूमधून Sales & Marketing उघडा.',
      'CRM -> Leads मध्ये जाऊन नवीन ग्राहक (Lead) जोडा किंवा "Import Excel" वापरून एकाच वेळी सर्व ग्राहक अपलोड करा.',
      'पॅनेल किंवा ऑटोमेशनच्या गरजेनुसार Enquiry बनवा आणि जीएसटी कोटेशन (Quotation) तयार करा.',
      'Customer Service / Follow-Ups मध्ये कॉल, मीटिंग आणि पुढची फॉलोअप तारीख नोंदवा.',
      'मंजूर झालेले कोटेशन Sales Order आणि Invoice मध्ये रूपांतरित करा.',
    ],
    quickQuestions: [
      'नवीन लीड (Lead) कसा जोडायचा आणि कोटेशन कसे बनवायचे?',
      'ग्राहकांचे फॉलोअप आणि कॉल लॉग कसे ठेवायचे?',
      'एक्सेल (Excel) मधून ग्राहक किंवा लीड कसे अपलोड करायचे?',
      'सेल्स / POS मधून बिल (Invoice) कसे बनवायचे?',
    ],
    actions: [
      { label: 'सेल्स आणि मार्केटिंग उघडा', route: '/sales-marketing' },
      { label: 'CRM लीड्स उघडा', route: '/crm/leads' },
    ],
    faqs: [
      {
        patterns: ['लीड', 'ग्राहक', 'lead', 'add lead', 'new lead', 'नवीन'],
        question: 'नवीन लीड (Lead) कसा जोडायचा?',
        answer:
          'Sales & Marketing मध्ये नवीन लीड जोडण्यासाठी:\n1. CRM -> Leads (/crm/leads) उघडा आणि "+ New Lead" वर क्लिक करा.\n2. कंपनीचे नाव, संपर्क व्यक्ती, फोन/ईमेल, पॅनेल/प्रॉडक्टची माहिती (उदा. VFD/STP पॅनेल, BMS, Booster Pump) आणि पुढची फॉलोअप तारीख भरा.\n3. ग्राहक पात्र ठरल्यावर Sales Pipeline (/crm/pipeline) मधून टप्पा पुढे न्या किंवा थेट कोटेशन तयार करा.',
        actions: [
          { label: 'CRM लीड्स उघडा', route: '/crm/leads' },
          { label: 'सेल्स पाइपलाइन उघडा', route: '/crm/pipeline' },
        ],
      },
      {
        patterns: ['कोटेशन', 'भाव', 'दर', 'जीएसटी', 'quotation', 'quote', 'gst'],
        question: 'जीएसटी कोटेशन (GST Quotation) कसे तयार करायचे?',
        answer:
          'ग्राहकासाठी कोटेशन बनवण्यासाठी:\n1. CRM -> Quotations (/crm/quotations) उघडा किंवा "+ Create -> New CRM Lead / Quotation" निवडा.\n2. ग्राहक निवडा, पॅनेल किंवा उपकरणाचे आयटम, संख्या, HSN कोड आणि दर भरा.\n3. जीएसटी आणि एकूण रक्कम आपोआप मोजली जाते — कोटेशन सेव्ह करून PDF डाउनलोड किंवा शेअर करा.',
        actions: [{ label: 'कोटेशन उघडा', route: '/crm/quotations' }],
      },
      {
        patterns: ['फॉलोअप', 'कॉल', 'भेट', 'मीटिंग', 'follow', 'call', 'visit'],
        question: 'फॉलोअप, कॉल आणि साइट व्हिजिट कसे ट्रॅक करायचे?',
        answer:
          'सेल्स प्रतिनिधी Customer Service / Follow-Ups (/crm/follow-ups), Calls (/crm/calls) आणि Site Visits (/crm/site-visits) मध्ये ग्राहकांशी झालेली सर्व चर्चा नोंदवू शकतात. पुढची फॉलोअप तारीख दिल्यास डॅशबोर्डवर वेळेवर रिमाइंडर दिसतो.',
        actions: [
          { label: 'फॉलोअप उघडा', route: '/crm/follow-ups' },
          { label: 'कॉल लॉग उघडा', route: '/crm/calls' },
        ],
      },
      {
        patterns: ['एक्सेल', 'अपलोड', 'import', 'excel', 'bulk'],
        question: 'एक्सेल मधून ग्राहक यादी कशी अपलोड करायची?',
        answer:
          'Sales & Marketing Workspace (/crm/dashboard) मधील वरच्या उजव्या बाजूला असलेल्या "Import Excel" बटणावर क्लिक करा. तुमची .xlsx किंवा .csv फाईल अपलोड करा, कॉलम तपासा आणि कन्फर्म करा.',
        actions: [{ label: 'CRM वर्कस्पेस उघडा', route: '/crm/dashboard' }],
      },
      {
        patterns: ['बिल', 'इनव्हॉइस', 'पेमेंट', 'invoice', 'pos', 'bill'],
        question: 'POS / सेल्स मधून बिल (Invoice) कसे काढायचे?',
        answer:
          'डॅशबोर्ड किंवा मेनूमधून Point of Sale (POS) / Invoices (/crm/invoices) उघडा. ग्राहकाची किंवा ऑर्डरची निवड करून टॅक्स इनव्हॉइस तयार करा, पेमेंट स्थिती नोंदवा आणि प्रिंट काढा.',
        actions: [{ label: 'इनव्हॉइस / POS उघडा', route: '/crm/invoices' }],
      },
    ],
  },
  TASKS: {
    name: 'टास्क मॅनेजर आणि माझे दैनिक काम (Task & Daily Work)',
    keywords: [
      'टास्क', 'काम', 'दैनिक', 'ब्लॉकर', 'ड्रॅग', 'अलार्म', 'रिमाइंडर',
      'नोटिफिकेशन', 'असाईन', 'task', 'daily work', 'blocker', 'drag', 'alarm',
    ],
    overview:
      'प्रमाणित कर्मचाऱ्यांना टास्क असाईन करा, Drag & Drop वापरून टास्क किंवा Blocker नेमा, Kanban/Table मध्ये प्रगती पहा आणि संध्याकाळी ६:०० वाजेपूर्वी My Daily Work अपडेट सबमिट करा.',
    howToUse: [
      '"+ New Task" वर क्लिक करून शीर्षक, श्रेणी, कर्मचारी (Assignee), प्राधान्य (Priority), अंतिम तारीख आणि Blocker जोडा.',
      '"Drag Assign / Blocker" बटण वापरून कर्मचाऱ्याचे नाव थेट टास्क कार्डवर ड्रॅग करून असाईन किंवा ब्लॉकर म्हणून नेमा.',
      'संबंधित कर्मचाऱ्याला लगेच नोटिफिकेशन बेल व पॉपअप अलर्ट ("TASK ASSIGNEE" किंवा "YOU ARE BLOCKER") दिसतो.',
      '"My Daily Work" टॅबवर जाऊन संध्याकाळी ५:४५ ते ६:०० दरम्यान आजचे काम आणि उद्याचे नियोजन सबमिट करा.',
    ],
    quickQuestions: [
      'Drag & Drop वापरून कर्मचारी असाईन किंवा ब्लॉकर कसा नेमायचा?',
      'My Daily Work आणि संध्याकाळी ५:४५ चा अलार्म कसा काम करतो?',
      'टास्क व ब्लॉकरचे नोटिफिकेशन कर्मचाऱ्याला कसे दिसते?',
      'अॅडमिन आणि सामान्य कर्मचारी दैनिक अहवाल कसा पाहू शकतात?',
    ],
    actions: [
      { label: 'टास्क मॅनेजर उघडा', route: '/tasks' },
      { label: 'माझे दैनिक काम उघडा', route: '/tasks?tab=daily' },
    ],
    faqs: [
      {
        patterns: ['ड्रॅग', 'ब्लॉकर', 'असाईन', 'drag', 'drop', 'blocker', 'assign'],
        question: 'Drag & Drop वापरून असाईन किंवा ब्लॉकर कसा करायचा?',
        answer:
          'Task Manager (/tasks) मध्ये:\n1. फिल्टर बारमधील "Drag Assign / Blocker" बटणावर क्लिक करा.\n2. "Assign Task" (केशरी) किंवा "Mark as Blocker" (लाल) पर्याय निवडा.\n3. कर्मचाऱ्याची चिप पकडून Table, List किंवा Kanban मधील कोणत्याही टास्कवर सोडा.\n4. कर्मचाऱ्याला लगेच बेल नोटिफिकेशन आणि पॉपअप सूचना मिळते.',
        actions: [{ label: 'टास्क मॅनेजर उघडा', route: '/tasks' }],
      },
      {
        patterns: ['दैनिक', 'अलार्म', '५:४५', '६', 'फोटो', 'व्हिडिओ', 'daily', 'alarm', 'backfill'],
        question: 'My Daily Work आणि चुकलेल्या दिवसाचे अपडेट कसे भरायचे?',
        answer:
          'Task Manager -> My Daily Work (/tasks?tab=daily) मध्ये:\n1. आजचे काम, उद्याचे नियोजन, शिफ्ट, कामाचे तास आणि हवे असल्यास फोटो/व्हिडिओ जोडा.\n2. दररोज संध्याकाळी ५:४५ ते ६:०० दरम्यान अलार्म सिस्टम सर्व कर्मचाऱ्यांना कामाची आठवण करून देते.\n3. ६ वाजेनंतर किंवा पुढील दिवशी "Previous Day" पर्याय निवडून मागील दिवसाचे काम भरता येते (रिपोर्टमध्ये Alert दाखवला जातो).\n4. अॅडमिन "All Employees" अहवाल पाहून CSV/PDF डाउनलोड करू शकतात.',
        actions: [{ label: 'माझे दैनिक काम उघडा', route: '/tasks?tab=daily' }],
      },
      {
        patterns: ['नोटिफिकेशन', 'बेल', 'अलर्ट', 'notification', 'bell', 'alert'],
        question: 'टास्क आणि ब्लॉकरचे नोटिफिकेशन कसे काम करते?',
        answer:
          'जेव्हा तुम्ही एखाद्या कर्मचाऱ्याला टास्क असाईन करता किंवा Blocker म्हणून टॅग करता, तेव्हा त्या व्यक्तीला वरच्या उजव्या बेल आयकॉनमध्ये आणि स्क्रीनवर थेट पॉपअपमध्ये Task ID, नाव आणि भूमिका ("TASK ASSIGNEE" किंवा "YOU ARE BLOCKER") दिसते.',
        actions: [{ label: 'टास्क मॅनेजर उघडा', route: '/tasks' }],
      },
    ],
  },
  PRODUCTION: {
    name: 'उत्पादन आणि पॅनेल मॅन्युफॅक्चरिंग (Production)',
    keywords: [
      'उत्पादन', 'प्रॉडक्शन', 'पॅनेल', 'बॅच', 'टेस्टिंग', 'पंप', 'बूस्टर',
      'डिस्पॅच', 'क्वालिटी', 'production', 'panel', 'booster', 'bom', 'testing', 'fat',
    ],
    overview:
      'इलेक्ट्रिकल कंट्रोल पॅनेल डिझाइन, Booster Pump Calculator आणि BOM गणना, प्रोडक्शन बॅचेस, FAT क्वालिटी टेस्टिंग आणि डिस्पॅच लॉग व्यवस्थापित करा.',
    howToUse: [
      'पंप पॅनेल साईझिंग आणि मटेरियल BOM किंमत मोजण्यासाठी Booster Pump Calculator (/production/booster-pump-calculator) उघडा.',
      'Production (/production/management) मध्ये "+ New Production Start" वरून नवीन बॅच सुरू करा.',
      'Product Testing मध्ये वायरिंग, PCB असेंब्ली आणि QA तपासणीचे निष्कर्ष नोंदवा.',
      'तपासणी पास झालेली पॅनेल्स Tested OK व Dispatch Log मध्ये हलवा.',
    ],
    quickQuestions: [
      'Booster Pump Calculator आणि BOM कसा वापरायचा?',
      'नवीन Production Batch आणि FAT Testing कसे नोंदवायचे?',
      'STP, VFD आणि MCC/PCC पॅनेल स्पेसिफिकेशन्स कुठे दिसतात?',
    ],
    actions: [
      { label: 'प्रॉडक्शन उघडा', route: '/production/management' },
      { label: 'बूस्टर पंप कॅल्क्युलेटर उघडा', route: '/production/booster-pump-calculator' },
    ],
    faqs: [
      {
        patterns: ['बूस्टर', 'पंप', 'कॅल्क्युलेटर', 'bom', 'booster', 'pump'],
        question: 'Booster Pump Calculator कसा वापरायचा?',
        answer:
          'Booster Pump Calculator (/production/booster-pump-calculator) उघडा. पंप कॉन्फिगरेशन, HP/kW रेटिंग, स्टार्टर प्रकार आणि एन्क्लोजर निवडा — सिस्टीम आपोआप सर्व स्विचगियर आणि एकूण BOM किंमत मोजून देते.',
        actions: [{ label: 'बूस्टर कॅल्क्युलेटर उघडा', route: '/production/booster-pump-calculator' }],
      },
      {
        patterns: ['बॅच', 'टेस्टिंग', 'तपासणी', 'डिस्पॅच', 'batch', 'testing', 'fat', 'dispatch'],
        question: 'Production Batch आणि Quality Testing कसे चालते?',
        answer:
          'Production (/production/management) मध्ये बॅच तयार करून असेंब्ली टप्पे नोंदवा, Product Testing विभागात मेकॅनिकल/इलेक्ट्रिकल/FAT टेस्ट पूर्ण करा आणि Tested OK पॅनेल डिस्पॅच करा.',
        actions: [{ label: 'प्रॉडक्शन मॅनेजमेंट उघडा', route: '/production/management' }],
      },
    ],
  },
  HR: {
    name: 'मानव संसाधन आणि हजेरी (HR & Attendance)',
    keywords: [
      'एचआर', 'कर्मचारी', 'रजा', 'हजेरी', 'पगार', 'शिफ्ट', 'लॉकआउट', 'खर्च',
      'hr', 'employee', 'leave', 'attendance', 'payroll', 'lockout',
    ],
    overview:
      'नवीन कर्मचाऱ्यांची नोंदणी (Admin मंजुरीसह), शिफ्ट, बायोमेट्रिक हजेरी, रजा अर्ज, पगार (Payroll), ऑफिस खर्च व्हाउचर आणि लॉक झालेले अकाउंट अनलॉक करणे व्यवस्थापित करा.',
    howToUse: [
      'HR -> Employee Profile मध्ये नवीन कर्मचाऱ्याची माहिती भरा (लॉगिन पासवर्ड आणि मॉड्यूल परवानग्या Admin द्वारे दिल्या जातात).',
      'Shift Setup आणि Attendance & Leave मधून हजेरी व रजा तपासा.',
      'रजा अर्ज, ऑफिस खर्च व्हाउचर आणि पगार बिल मंजूर करा.',
      '१० वेळा निष्क्रिय राहिल्याने लॉक झालेले खाते Idle Security & Lockouts मधून अनलॉक करा.',
    ],
    quickQuestions: [
      'नवीन कर्मचारी कसा जोडायचा आणि त्याला मॉड्यूल प्रवेश कसा द्यायचा?',
      '१० इनअॅक्टिव्ह लॉगआउटमुळे लॉक झालेले खाते कसे उघडायचे?',
      'कर्मचारी ऑफिस खर्च व्हाउचर कुठे भरू शकतात?',
    ],
    actions: [
      { label: 'HR मॉड्यूल उघडा', route: '/hr' },
      { label: 'Admin कन्सोल उघडा', route: '/admin' },
    ],
    faqs: [
      {
        patterns: ['कर्मचारी', 'नोंदणी', 'पासवर्ड', 'प्रवेश', 'onboard', 'employee', 'access'],
        question: 'HR आणि Admin दरम्यान नवीन कर्मचारी नोंदणी कशी होते?',
        answer:
          'HR (/hr) मध्ये कर्मचाऱ्याचे प्रोफाइल तयार करून Admin कडे पाठवा. Admin (/admin) मध्ये खाते मंजूर केले जाते, एकच अधिकृत पासवर्ड सेट केला जातो आणि आवश्यक ERP मॉड्यूल्स दिले जातात.',
        actions: [
          { label: 'HR मॉड्यूल उघडा', route: '/hr' },
          { label: 'Admin कन्सोल उघडा', route: '/admin' },
        ],
      },
      {
        patterns: ['लॉक', 'अनलॉक', 'निष्क्रिय', 'lock', 'lockout', 'unlock', 'idle'],
        question: 'Idle Lockout अकाउंट कसे अनलॉक करायचे?',
        answer:
          'HR -> Idle Security & Lockouts (/hr) मध्ये जाऊन लॉक झालेला युजर आयडी पहा आणि लॉगिन प्रवेश पुन्हा सुरू करा.',
        actions: [{ label: 'HR मॉड्यूल उघडा', route: '/hr' }],
      },
    ],
  },
  ADMIN: {
    name: 'अॅडमिनिस्ट्रेशन आणि सुरक्षा (Admin)',
    keywords: [
      'अॅडमिन', 'पासवर्ड', 'परवानगी', 'विभाग', 'टीम', 'डेटाबेस', 'लॉग',
      'admin', 'password', 'reset', 'permission', 'department',
    ],
    overview:
      'HR कडून आलेल्या कर्मचाऱ्यांना मंजुरी देणे, युजर पासवर्ड रीसेट करणे, मॉड्यूल परवानग्या देणे, अधिकृत विभाग व टीम तयार करणे आणि ऑडिट लॉग तपासण्याचे मुख्य केंद्र.',
    howToUse: [
      'Admin -> Requests मधून प्रलंबित HR कर्मचारी अर्ज मंजूर करा.',
      'Users विभागातून सक्रिय लॉगिन पहा, पासवर्ड बदला (फक्त Admin मधूनच पासवर्ड बदलता येतो) आणि मॉड्यूल हक्क निवडा.',
      'Admin (/admin) मधील Organization टॅबवर अधिकृत विभाग (Departments) आणि टीम तयार करा.',
      'Audit Logs व Database Portal (/admin/database) मधून सिस्टीममधील बदल तपासा.',
    ],
    quickQuestions: [
      'SAARK ERP मध्ये युजरचा पासवर्ड कुठे बदलायचा किंवा रीसेट करायचा?',
      'कर्मचाऱ्याला ठराविक मॉड्यूलचाच प्रवेश कसा द्यायचा?',
      'नवीन विभाग (Department) आणि टीम कशी बनवायची?',
    ],
    actions: [{ label: 'Admin कन्सोल उघडा', route: '/admin' }],
    faqs: [
      {
        patterns: ['पासवर्ड', 'बदला', 'रीसेट', 'password', 'reset', 'login'],
        question: 'युजरचा पासवर्ड कुठे बदलायचा?',
        answer:
          'संपूर्ण ERP मध्ये पासवर्ड बदलण्याची आणि रीसेट करण्याची सोय फक्त Admin मॉड्यूल (/admin) मधील User Management मध्ये ठेवली आहे, जेणेकरून पासवर्डमध्ये कोणताही गोंधळ राहणार नाही.',
        actions: [{ label: 'Admin कन्सोल उघडा', route: '/admin' }],
      },
      {
        patterns: ['मॉड्यूल', 'परवानगी', 'हक्क', 'module', 'permission', 'access'],
        question: 'युजरसाठी मॉड्यूल्स कसे नियंत्रित करायचे?',
        answer:
          'Admin (/admin) -> Users मध्ये संबंधित युजर एडिट करा आणि Assigned ERP Modules मधून आवश्यक मॉड्यूल्स निवडा.',
        actions: [{ label: 'Admin कन्सोल उघडा', route: '/admin' }],
      },
    ],
  },
  OPERATIONS: {
    name: 'खरेदी, इन्व्हेंटरी आणि अकाउंट्स (Purchase & Accounts)',
    keywords: [
      'खरेदी', 'पुरवठादार', 'स्टॉक', 'इन्व्हेंटरी', 'अकाउंट्स', 'बँक', 'चेक', 'रोख',
      'purchase', 'vendor', 'inventory', 'accounts', 'bank', 'cheque',
    ],
    overview:
      'पुरवठादार (Vendors), Purchase Orders, स्टोअर इन्व्हेंटरी, बँक व रोख व्यवहार, खर्च/उत्पन्न व्हाउचर, चेक आणि आर्थिक अहवाल व्यवस्थापित करा.',
    howToUse: [
      'Supply Chain & Vendors (/vendors) मध्ये पुरवठादार जोडा आणि Purchase Orders (/purchase/orders) मधून PO काढा.',
      'Inventory (/inventory) मध्ये मटेरियल स्टॉक आणि GRN तपासणी ठेवा.',
      'Accounts (/accounts) मध्ये बँक, रोख व्यवहार, खर्च आणि चेक नोंदी ठेवा.',
    ],
    quickQuestions: [
      'पुरवठादारासाठी Purchase Order (PO) कशी तयार करायची?',
      'Inventory स्टॉक पातळी कशी तपासायची?',
      'बँक, रोख आणि चेक व्यवहार कुठे नोंदवायचे?',
    ],
    actions: [
      { label: 'परचेस ऑर्डर उघडा', route: '/purchase/orders' },
      { label: 'अकाउंट्स उघडा', route: '/accounts' },
    ],
    faqs: [
      {
        patterns: ['खरेदी', 'ऑर्डर', 'पुरवठादार', 'purchase', 'po', 'vendor'],
        question: 'Purchase Orders आणि Vendors कसे वापरायचे?',
        answer:
          'Purchase Orders (/purchase/orders) किंवा Supply Chain & Vendors (/vendors) उघडून पुरवठादाराची नोंद करा, मटेरियल व जीएसटीसह PO बनवा आणि डिलिव्हरी ट्रॅक करा.',
        actions: [
          { label: 'परचेस ऑर्डर उघडा', route: '/purchase/orders' },
          { label: 'पुरवठादार उघडा', route: '/vendors' },
        ],
      },
      {
        patterns: ['बँक', 'रोख', 'चेक', 'अकाउंट', 'account', 'bank', 'cash', 'cheque'],
        question: 'बँक, रोख आणि चेक व्यवहार कसे ठेवायचे?',
        answer:
          'Accounts & Finance (/accounts) उघडा किंवा Sales & Marketing मधील Bank & Cash व Expense/Income टॅबमधून सर्व आर्थिक व्यवहार नोंदवा.',
        actions: [{ label: 'अकाउंट्स उघडा', route: '/accounts' }],
      },
    ],
  },
  GENERAL: {
    name: 'SAARK ERP नेव्हिगेशन आणि स्क्रीन मोड (Dark / White)',
    keywords: [
      'डार्क', 'व्हाईट', 'थीम', 'स्क्रीन', 'डॅशबोर्ड', 'मदत', 'लॉक', 'कसे वापरावे',
      'dark', 'white', 'light', 'theme', 'mode', 'help', 'dashboard',
    ],
    overview:
      'मंजूर ERP मॉड्यूल्समध्ये काम करा, Dark आणि White Screen Mode सहज बदला, बेल आयकॉनवरून ताजी नोटिफिकेशन्स पहा आणि Voice किंवा Text ने AI Help ची मदत घ्या.',
    howToUse: [
      'वरच्या बारमधील (किंवा मोबाईल मेनू ड्रॉवरमधील) "White View" / "Dark View" बटणाने संपूर्ण सिस्टीमचा रंग बदला.',
      'वरच्या उजव्या बेल आयकॉनवर टास्क असाईनमेंट, ब्लॉकर अलर्ट आणि आजचे वाढदिवस पहा.',
      'दुसऱ्या मॉड्यूलमध्ये जाण्यासाठी वरच्या डाव्या बाजूला असलेल्या "Back to Dashboard" वर क्लिक करा.',
      'कधीही "AI Help" वर क्लिक करून मराठी किंवा इंग्रजीत व्हॉइस व टेक्स्टद्वारे प्रश्न विचारा.',
    ],
    quickQuestions: [
      'Dark आणि White स्क्रीन मोड कसा बदलायचा?',
      'Sales & Marketing आणि Task Manager मध्ये काय करता येते?',
    ],
    actions: [{ label: 'डॅशबोर्ड उघडा', route: '/dashboard' }],
    faqs: [
      {
        patterns: ['डार्क', 'व्हाईट', 'थीम', 'रंग', 'dark', 'white', 'light', 'theme', 'mode'],
        question: 'Dark आणि White Mode कसा बदलायचा?',
        answer:
          'वरच्या हेडर बारमधील "White View" / "Dark View" बटणावर क्लिक करा (लॉगिन, HR, Production, Sales आणि मोबाईल मेनूमध्येही उपलब्ध आहे). तुमची निवड आपोआप सेव्ह राहते.',
        actions: [{ label: 'डॅशबोर्ड उघडा', route: '/dashboard' }],
      },
    ],
  },
};
