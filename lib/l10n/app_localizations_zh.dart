// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Chinese (`zh`).
class AppLocalizationsZh extends AppLocalizations {
  AppLocalizationsZh([String locale = 'zh']) : super(locale);

  @override
  String get appTitle => 'EMERS 紧急救援';

  @override
  String get login => '登录';

  @override
  String get signUp => '注册';

  @override
  String get username => '用户名';

  @override
  String get emailOrUsername => '电子邮件或用户名';

  @override
  String get usernameInUse => '用户名已被占用';

  @override
  String get usernameRequired => '用户名是必填项';

  @override
  String get invalidUsername => '用户名必须以 @ 开头且至少 4 个字符';

  @override
  String get email => '电子邮件';

  @override
  String get password => '密码';

  @override
  String get continueWithGoogle => '使用 Google 继续';

  @override
  String get emergencyGuest => '紧急情况？以访客身份进入';

  @override
  String get settings => '设置';

  @override
  String get language => '语言';

  @override
  String get darkMode => '深色模式';

  @override
  String get logout => '退出登录';

  @override
  String get medicalId => '医疗 ID';

  @override
  String get nearestAed => '最近的 AED';

  @override
  String get nearbyHospitals => '附近的医院';

  @override
  String get reportAed => '报告 AED';

  @override
  String get aiChat => 'AI 聊天';

  @override
  String get firstAidAssistant => '急救助手';

  @override
  String get medicalAssistant => '医疗助手';

  @override
  String get chatWelcomeSub => '今天有什么我可以帮您的吗？';

  @override
  String get injuryScan => '伤情扫描';

  @override
  String get audioTriage => '语音分诊';

  @override
  String get firstAidManuals => '急救手册';

  @override
  String get multilingualAssist => '多语言协助';

  @override
  String get triageHistory => '分诊历史';

  @override
  String get previousQueries => '历史查询';

  @override
  String get selectAssistantLanguage => '选择助手语言';

  @override
  String chatLanguageSet(String language) {
    return '我现在将以$language为您提供帮助。';
  }

  @override
  String get dashboard => '仪表板';

  @override
  String get welcome => '欢迎';

  @override
  String get systemDiagnostics => '系统诊断';

  @override
  String get testSos => '测试 SOS';

  @override
  String get battery => '电池';

  @override
  String get signal => '信号';

  @override
  String get status => '状态';

  @override
  String get quickActions => '快速操作';

  @override
  String get chatWithEmera => '与 EMERA AI 聊天';

  @override
  String get injuryRecognition => '伤害识别';

  @override
  String get previousReports => '历史报告';

  @override
  String get trainingModule => '培训模块';

  @override
  String get emergencySignalActive => '紧急信号已激活';

  @override
  String get cprRhythmActive => 'CPR 节奏已激活';

  @override
  String get startAedBeep => '启动 AED 鸣叫以获取 CPR 节奏';

  @override
  String get lat => '纬度';

  @override
  String get long => '经度';

  @override
  String get accuracy => '准确度';

  @override
  String get high => '高';

  @override
  String get emergencyActions => '紧急行动';

  @override
  String get slideToCall999 => '滑动拨打 999';

  @override
  String get slideToReport => '滑动进行报告';

  @override
  String get cprGuidance => 'CPR 指南 DRSABCD';

  @override
  String get emergencyHelper => '紧急助手';

  @override
  String get flashOn => '手电筒开启';

  @override
  String get flashOff => '手电筒关闭';

  @override
  String get sirenOn => '警报开启';

  @override
  String get sirenOff => '警报关闭';

  @override
  String get aedBeepSpeed => 'AED 鸣叫速度';

  @override
  String get stop => '停止';

  @override
  String get start => '开始';

  @override
  String get cprGuidanceTitle => 'CPR 指南';

  @override
  String get swipeSteps => '滑动以查看 DRSABCD 步骤';

  @override
  String get step => '步骤';

  @override
  String get cprTip => '提示：保持冷静并完全按照步骤操作，然后滑动进行下一步。';

  @override
  String get searchThisArea => '搜索此区域';

  @override
  String get nearestAedLocator => '最近的 AED 定位器';

  @override
  String get reportAedButton => '报告 AED';

  @override
  String get communityVerified => '社区认证';

  @override
  String get nearestAedOption => '最近的 AED';

  @override
  String get aedOption => 'AED 选项';

  @override
  String get getDirections => '获取路线';

  @override
  String get noAedsFound => '该区域未找到 AED。搜索关键词：\'AED\'。';

  @override
  String get maps => '地图';

  @override
  String get call => '呼叫';

  @override
  String get noHospitalsFound => '该区域未找到医院。';

  @override
  String get medicalIdProtected => '医疗 ID 已保护';

  @override
  String get medicalIdProtectedSub => '登录以查看和编辑您的个人医疗信息。';

  @override
  String get loginSignUp => '登录 / 注册';

  @override
  String get updateName => '更新姓名';

  @override
  String get cancel => '取消';

  @override
  String get save => '保存';

  @override
  String get editName => '编辑姓名';

  @override
  String get editReport => '编辑报告';

  @override
  String get verifyReport => '标记为已认证';

  @override
  String get healthAnalyzer => '健康分析仪';

  @override
  String get admin => '管理';

  @override
  String get aedReviewDashboard => 'AED 审核仪表板';

  @override
  String get changePassword => '更改密码';

  @override
  String get biometricLock => '生物识别锁';

  @override
  String get emergencyContacts => '紧急联系人';

  @override
  String get emergencyContact => '紧急联系人';

  @override
  String get testMode => '测试模式 (调试)';

  @override
  String get exitGuestMode => '退出访客模式';

  @override
  String get personalDetails => '个人详情';

  @override
  String get fullName => '全名';

  @override
  String get phoneNumber => '电话号码';

  @override
  String get streetAddress => '街道地址';

  @override
  String get postcode => '邮政编码';

  @override
  String get city => '城市';

  @override
  String get state => '州';

  @override
  String get contactName => '联系人姓名';

  @override
  String get relationship => '关系';

  @override
  String get dateOfBirth => '出生日期';

  @override
  String get bloodGroup => '血型';

  @override
  String get specifyRareBlood => '指定稀有血型';

  @override
  String get medicalConditions => '医疗状况';

  @override
  String get medications => '药物';

  @override
  String get identityVerification => '身份验证';

  @override
  String get takeSelfie => '自拍';

  @override
  String get completeSetup => '完成设置';

  @override
  String get continueButton => '继续';

  @override
  String get back => '返回';

  @override
  String get none => '无';

  @override
  String get required => '必填';

  @override
  String get medicalInfoGuide => '请为急救人员提供准确的信息。';

  @override
  String get selfieGuide => '一张清晰的照片有助于救援人员快速识别您的身份。';

  @override
  String get analysisResults => '分析结果';

  @override
  String get mostLikely => '最有可能';

  @override
  String get editProfile => '编辑个人资料';

  @override
  String get supportAndFeedback => '支持与反馈';

  @override
  String get submitFeedback => '提交反馈';

  @override
  String get reportBug => '报告错误';

  @override
  String get points => '积分';

  @override
  String get addUsername => '添加用户名';

  @override
  String get usernameAvailable => '用户名可用';

  @override
  String get usernameTaken => '用户名已被占用';

  @override
  String get feedbackSuccess => '感谢您的反馈！';

  @override
  String get bugReportSuccess => '错误报告成功。谢谢！';

  @override
  String get weight => '体重';

  @override
  String get height => '身高';
}
