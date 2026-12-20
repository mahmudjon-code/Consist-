import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/data_refresh.dart';
import '../../core/strings.dart';
import '../../data/app_database.dart';

class SkillsSection extends ConsumerStatefulWidget {
  const SkillsSection({super.key});

  @override
  ConsumerState<SkillsSection> createState() => _SkillsSectionState();
}

class _SkillsSectionState extends ConsumerState<SkillsSection> {
  List<Map<String, dynamic>> _skills = [];
  Map<String, List<Map<String, dynamic>>> _logs = {};
  bool _loading = true;
  bool _saving = false;

  static const _suggestions = <Map<String, String>>[
    {'id':'english','name':'Английский язык','en':'English','desc':'Говорение, аудирование и активный словарь','descEn':'Speaking, listening and active vocabulary','cat':'Языки','catEn':'Languages','min':'15'},
    {'id':'programming','name':'Программирование','en':'Programming','desc':'Писать код и решать задачи','descEn':'Write code and solve problems','cat':'Технологии','catEn':'Technology','min':'20'},
    {'id':'critical','name':'Критическое мышление','en':'Critical thinking','desc':'Проверять аргументы, факты и источники','descEn':'Evaluate arguments, facts and sources','cat':'Мышление','catEn':'Thinking','min':'15'},
    {'id':'speaking','name':'Публичные выступления','en':'Public speaking','desc':'Тренировать ясную речь и объяснения','descEn':'Practice clear explanations and speaking','cat':'Коммуникация','catEn':'Communication','min':'10'},
    {'id':'reading','name':'Глубокое чтение','en':'Deep reading','desc':'Читать внимательно и фиксировать идеи','descEn':'Read carefully and capture key ideas','cat':'Обучение','catEn':'Learning','min':'20'},
    {'id':'writing','name':'Письменная речь','en':'Writing','desc':'Писать короткие тексты и улучшать ясность','descEn':'Write short texts and improve clarity','cat':'Коммуникация','catEn':'Communication','min':'15'},
    {'id':'finance','name':'Финансовая грамотность','en':'Financial literacy','desc':'Изучать бюджет, сбережения и решения','descEn':'Learn budgeting, saving and decisions','cat':'Практика','catEn':'Practical life','min':'15'},
    {'id':'learning','name':'Навык обучения','en':'Learning how to learn','desc':'Активное вспоминание и интервальное повторение','descEn':'Retrieval practice and spaced repetition','cat':'Обучение','catEn':'Learning','min':'15'},
    {'id':'time_management','name':'Управление временем','en':'Time management','desc':'Планировать задачи реалистично и оставлять запас','descEn':'Plan tasks realistically and leave buffer time','cat':'Самоорганизация','catEn':'Self-management','min':'10'},
    {'id':'digital_safety','name':'Цифровая безопасность','en':'Digital safety','desc':'Защищать аккаунты и распознавать мошенничество','descEn':'Protect accounts and recognize scams','cat':'Технологии','catEn':'Technology','min':'10'},
    {'id':'problem_solving','name':'Решение проблем','en':'Problem solving','desc':'Разбивать сложные задачи на проверяемые шаги','descEn':'Break complex problems into testable steps','cat':'Мышление','catEn':'Thinking','min':'15'},
  ];

  bool get _ru => ref.read(stringsProvider).ru;

  @override
  void initState() {
    super.initState();
    appDataRevision.addListener(_load);
    _load();
  }

  @override
  void dispose() {
    appDataRevision.removeListener(_load);
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final db = await AppDatabase.instance.database;
      final skills = await db.query('skills', where:'active = 1', orderBy:'position ASC, created_at ASC');
      final rows = await db.query('skill_log', orderBy:'date DESC');
      final grouped = <String, List<Map<String, dynamic>>>{};
      for (final row in rows) { grouped.putIfAbsent(row['skill_id'] as String, () => []).add(row); }
      if (!mounted) return;
      setState(() { _skills = skills; _logs = grouped; _loading = false; });
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _addSkill(Map<String, String> item) async {
    if (_saving) return;
    setState(() => _saving = true);
    try {
      final db = await AppDatabase.instance.database;
      final count = (await db.rawQuery('SELECT COUNT(*) AS c FROM skills')).first['c'] as int;
      await db.insert('skills', {
        'id':item['id'], 'name':_ru ? item['name'] : item['en'],
        'description':_ru ? item['desc'] : item['descEn'],
        'category':_ru ? item['cat'] : item['catEn'],
        'suggested_minutes':int.parse(item['min']!),
        'created_at':DateTime.now().toIso8601String(), 'position':count, 'active':1,
      });
      notifyAppDataChanged();
      await _load();
    } catch (e) {
      _message(_ru ? tr(context, 'Не удалось добавить навык: $e', 'Could not add skill: $e') : 'Could not add skill: $e');
    } finally { if (mounted) setState(() => _saving = false); }
  }

  Future<void> _addCustom() async {
    final controller = TextEditingController();
    final name = await showDialog<String>(context:context, builder:(context) => AlertDialog(
      title:Text(_ru ? tr(context, 'Новый навык', 'New skill') : 'New skill'),
      content:TextField(controller:controller, autofocus:true, maxLength:50, decoration:InputDecoration(hintText:_ru ? tr(context, 'Название навыка', 'Skill name') : 'Skill name')),
      actions:[
        TextButton(onPressed:()=>Navigator.pop(context), child:Text(_ru ? tr(context, 'Отмена', 'Cancel') : 'Cancel')),
        FilledButton(onPressed:()=>Navigator.pop(context, controller.text.trim()), child:Text(_ru ? tr(context, 'Добавить', 'Add') : 'Add')),
      ],
    ));
    controller.dispose();
    if (name == null || name.trim().isEmpty) return;
    final db = await AppDatabase.instance.database;
    final count = (await db.rawQuery('SELECT COUNT(*) AS c FROM skills')).first['c'] as int;
    await db.insert('skills', {'id':DateTime.now().microsecondsSinceEpoch.toString(),'name':name.trim(),'description':'','category':_ru ? tr(context, 'Мой навык', 'My skill') : 'Custom','suggested_minutes':15,'created_at':DateTime.now().toIso8601String(),'position':count,'active':1});
    notifyAppDataChanged();
    await _load();
  }

  Future<void> _practice(Map<String, dynamic> skill) async {
    final minutes = TextEditingController(text:'${skill['suggested_minutes']}');
    final note = TextEditingController();
    final result = await showDialog<List<String>>(context:context, builder:(context) => AlertDialog(
      title:Text((_ru ? tr(context, 'Занятие: ', 'Session: ') : 'Practice: ') + (skill['name'] as String)),
      content:Column(mainAxisSize:MainAxisSize.min, children:[
        TextField(controller:minutes, keyboardType:TextInputType.number, decoration:InputDecoration(labelText:_ru ? tr(context, 'Минуты', 'Minutes') : 'Minutes')),
        const SizedBox(height:8),
        TextField(controller:note, maxLength:100, decoration:InputDecoration(labelText:_ru ? tr(context, 'Что изучил? (необязательно)', 'What did you learn? (optional)') : 'What did you learn? (optional)')),
      ]),
      actions:[
        TextButton(onPressed:()=>Navigator.pop(context), child:Text(_ru ? tr(context, 'Отмена', 'Cancel') : 'Cancel')),
        FilledButton(onPressed:(){
          final value = int.tryParse(minutes.text.trim());
          if (value != null && value > 0 && value <= 600) Navigator.pop(context,[value.toString(),note.text.trim()]);
        }, child:Text(_ru ? tr(context, 'Сохранить', 'Save') : 'Save')),
      ],
    ));
    minutes.dispose(); note.dispose();
    if (result == null) return;
    final db = await AppDatabase.instance.database;
    final now = DateTime.now();
    final date = now.year.toString().padLeft(4,'0') + '-' + now.month.toString().padLeft(2,'0') + '-' + now.day.toString().padLeft(2,'0');
    await db.insert('skill_log', {'id':DateTime.now().microsecondsSinceEpoch.toString(),'skill_id':skill['id'],'date':date,'minutes':int.parse(result[0]),'note':result[1]});
    notifyAppDataChanged();
    await _load();
  }

  Future<void> _remove(Map<String, dynamic> skill) async {
    final yes = await showDialog<bool>(context:context,builder:(context)=>AlertDialog(
      title:Text(_ru ? tr(context, 'Убрать навык?', 'Remove skill?') : 'Remove skill?'),
      content:Text(_ru ? tr(context, 'История занятий «', 'Practice history for “') + (skill['name'] as String) + tr(context, '» тоже будет удалена.', '” will also be deleted.') : 'Its practice history will also be deleted.'),
      actions:[
        TextButton(onPressed:()=>Navigator.pop(context,false),child:Text(_ru ? tr(context, 'Отмена', 'Cancel') : 'Cancel')),
        FilledButton(onPressed:()=>Navigator.pop(context,true),child:Text(_ru ? tr(context, 'Убрать', 'Remove') : 'Remove')),
      ],
    ));
    if (yes != true) return;
    final db = await AppDatabase.instance.database;
    await db.delete('skills',where:'id = ?',whereArgs:[skill['id']]);
    notifyAppDataChanged();
    await _load();
  }

  int _streak(List<Map<String,dynamic>> logs) {
    final days = logs.map((e)=>e['date'] as String).toSet();
    var cursor = DateTime.now();
    String key(DateTime d) => d.year.toString().padLeft(4,'0')+'-'+d.month.toString().padLeft(2,'0')+'-'+d.day.toString().padLeft(2,'0');
    if (!days.contains(key(cursor))) cursor=cursor.subtract(const Duration(days:1));
    var count=0;
    while(days.contains(key(cursor))){count++;cursor=cursor.subtract(const Duration(days:1));}
    return count;
  }

  int _minutes(List<Map<String,dynamic>> logs) => logs.fold(0,(sum,e)=>sum+(e['minutes'] as int? ?? 0));
  void _message(String value){if(mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(value)));}

  @override
  Widget build(BuildContext context) {
    ref.watch(stringsProvider);
    final theme=Theme.of(context); final scheme=theme.colorScheme;
    if(_loading) return const Center(child:CircularProgressIndicator());
    final active=_skills.map((e)=>e['id'] as String).toSet();
    final suggestions=_suggestions.where((e)=>!active.contains(e['id'])).toList();
    final allLogs=_logs.values.expand((e)=>e).toList();
    final totalMinutes=_minutes(allLogs);
    final today=DateTime.now().toIso8601String().substring(0,10);
    final todayCount=allLogs.where((e)=>e['date']==today).length;
    return Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
      Container(padding:const EdgeInsets.all(15),decoration:BoxDecoration(gradient:LinearGradient(colors:[scheme.primary.withOpacity(.17),scheme.tertiary.withOpacity(.08)]),borderRadius:BorderRadius.circular(17),border:Border.all(color:scheme.outlineVariant)),child:Row(children:[
        Icon(Icons.auto_awesome_rounded,size:30,color:scheme.primary),const SizedBox(width:11),
        Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
          Text(_ru ? tr(context, 'Навыки на всю жизнь', 'Skills for life') : 'Skills for life',style:theme.textTheme.titleMedium?.copyWith(fontWeight:FontWeight.w800)),
          const SizedBox(height:4),
          Text(_ru ? tr(context, 'Маленькая практика каждый день создаёт большое преимущество.', 'Small daily practice creates a big advantage.') : 'Small daily practice compounds into a lasting advantage.',style:theme.textTheme.bodySmall),
        ])),
      ])),
      const SizedBox(height:10),
      Row(children:[
        Expanded(child:_stat(context,_ru?tr(context, 'Минуты', 'Minutes'):'Minutes','$totalMinutes',Icons.timer_outlined)),
        const SizedBox(width:8),
        Expanded(child:_stat(context,_ru?tr(context, 'Сегодня', 'Today'):'Today','$todayCount',Icons.today_outlined)),
        const SizedBox(width:8),
        Expanded(child:_stat(context,_ru?tr(context, 'Навыки', 'Skills'):'Skills','${_skills.length}',Icons.bolt_rounded)),
      ]),
      const SizedBox(height:16),
      Row(mainAxisAlignment:MainAxisAlignment.spaceBetween,children:[
        Text(_ru?tr(context, 'Мои навыки', 'My skills'):'My skills',style:theme.textTheme.titleMedium?.copyWith(fontWeight:FontWeight.w800)),
        TextButton.icon(onPressed:_addCustom,icon:const Icon(Icons.add),label:Text(_ru?tr(context, 'Свой', 'Custom'):'Custom')),
      ]),
      if(_skills.isEmpty) _empty(context,_ru?tr(context, 'Пока нет навыков', 'No skills yet'):'No skills yet',_ru?tr(context, 'Добавь навык из подборки ниже.', 'Add a skill from the suggestions below.'):'Add a skill from the suggestions below.')
      else ..._skills.map((skill){
        final logs=_logs[skill['id']]??[];
        final suggestedMatches = _suggestions.where((item) => item['id'] == skill['id']).toList();
        final suggested = suggestedMatches.isEmpty ? null : suggestedMatches.first;
        final displayName = suggested == null
            ? skill['name'] as String
            : (_ru ? suggested['name']! : suggested['en']!);
        final displayDescription = suggested == null
            ? skill['description'] as String
            : (_ru ? suggested['desc']! : suggested['descEn']!);
        final days=logs.map((e)=>e['date']).toSet().length;
        final minutes=_minutes(logs);
        final stage=minutes>=600?4:minutes>=300?3:minutes>=120?2:minutes>=30?1:0;
        const previous=[0,30,120,300,600];
        const targets=[30,120,300,600,600];
        final stageProgress=stage==4?1.0:((minutes-previous[stage])/(targets[stage]-previous[stage])).clamp(0.0,1.0).toDouble();
        final stageRu=[tr(context, 'Первый шаг', 'First steps'),tr(context, 'Фундамент', 'Foundation'),tr(context, 'Регулярность', 'Consistency'),tr(context, 'Углубление', 'Deeper practice'),tr(context, 'Долгая практика', 'Long-term practice')];
        final stageEn=['First steps','Foundation','Consistency','Deeper practice','Long-term practice'];
        return Container(margin:const EdgeInsets.only(bottom:9),padding:const EdgeInsets.all(13),decoration:BoxDecoration(color:scheme.surfaceContainerHighest,borderRadius:BorderRadius.circular(15),border:Border.all(color:scheme.outlineVariant)),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
          Row(children:[
            Expanded(child:Text(displayName,style:theme.textTheme.titleSmall?.copyWith(fontWeight:FontWeight.w800))),
            IconButton(onPressed:()=>_remove(skill),tooltip:_ru?tr(context, 'Убрать', 'Remove'):'Remove',icon:const Icon(Icons.close_rounded)),
          ]),
          if(displayDescription.isNotEmpty) Text(displayDescription,style:theme.textTheme.bodySmall?.copyWith(color:scheme.onSurface.withOpacity(.65))),
          const SizedBox(height:8),
          Wrap(spacing:12,runSpacing:5,children:[
            _mini(context,Icons.local_fire_department_outlined,_ru?_streak(logs).toString()+tr(context, ' дн. подряд', ' days in a row'):_streak(logs).toString()+' day streak'),
            _mini(context,Icons.timer_outlined,_ru?_minutes(logs).toString()+tr(context, ' мин', ' min'):_minutes(logs).toString()+' min'),
            _mini(context,Icons.event_available_outlined,_ru?days.toString()+tr(context, ' дней практики', ' practice days'):days.toString()+' practice days'),
          ]),
          const SizedBox(height:10),
          Row(children:[
            Expanded(child:Text(_ru?stageRu[stage]:stageEn[stage],style:Theme.of(context).textTheme.labelMedium?.copyWith(fontWeight:FontWeight.w700,color:scheme.primary))),
            Text(_ru?tr(context, '$minutes / ${targets[stage]} мин', '$minutes / ${targets[stage]} min'):'$minutes / ${targets[stage]} min',style:Theme.of(context).textTheme.labelSmall),
          ]),
          const SizedBox(height:5),
          ClipRRect(borderRadius:BorderRadius.circular(8),child:LinearProgressIndicator(value:stageProgress,minHeight:6,backgroundColor:scheme.outlineVariant)),
          const SizedBox(height:10),
          SizedBox(width:double.infinity,child:FilledButton.icon(onPressed:()=>_practice(skill),icon:const Icon(Icons.add_task_rounded),label:Text(_ru?tr(context, 'Записать занятие', 'Log practice'):'Log practice'))),
        ]));
      }),
      const SizedBox(height:8),
      Text(_ru?tr(context, 'Навыки, которые стоит освоить', 'Skills worth learning'):'Useful skills to build',style:theme.textTheme.titleMedium?.copyWith(fontWeight:FontWeight.w800)),
      const SizedBox(height:7),
      ...suggestions.map((item)=>Container(margin:const EdgeInsets.only(bottom:7),padding:const EdgeInsets.all(11),decoration:BoxDecoration(color:scheme.surface,borderRadius:BorderRadius.circular(13),border:Border.all(color:scheme.outlineVariant)),child:Row(children:[
        Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
          Text(_ru?item['name']!:item['en']!,style:theme.textTheme.titleSmall?.copyWith(fontWeight:FontWeight.w700)),
          const SizedBox(height:3),
          Text(_ru?item['desc']!:item['descEn']!,style:theme.textTheme.bodySmall?.copyWith(color:scheme.onSurface.withOpacity(.65))),
          const SizedBox(height:3),
          Text((_ru?item['cat']:item['catEn'])!+' · '+item['min']!+(_ru?tr(context, ' мин', ' min'):' min'),style:theme.textTheme.labelSmall?.copyWith(color:scheme.primary)),
        ])),
        IconButton(onPressed:_saving?null:()=>_addSkill(item),icon:const Icon(Icons.add_circle_outline_rounded),color:scheme.primary),
      ]))),
      const SizedBox(height:6),
      Text(_ru?tr(context, 'Начни с 1–3 навыков. Регулярная практика полезнее длинного списка.', 'Start with 1–3 skills. Consistent practice is more useful than a long list.'):'Start with 1–3 skills. Consistent practice beats a long list.',style:theme.textTheme.bodySmall?.copyWith(color:scheme.onSurface.withOpacity(.65))),
    ]);
  }

  Widget _stat(BuildContext context,String title,String value,IconData icon){
    final s=Theme.of(context).colorScheme;
    return Container(padding:const EdgeInsets.all(9),decoration:BoxDecoration(color:s.surfaceContainerHighest,borderRadius:BorderRadius.circular(12),border:Border.all(color:s.outlineVariant)),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
      Icon(icon,size:16,color:s.primary),const SizedBox(height:5),
      Text(value,style:Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight:FontWeight.w800)),
      Text(title,maxLines:1,overflow:TextOverflow.ellipsis,style:Theme.of(context).textTheme.labelSmall),
    ]));
  }
  Widget _mini(BuildContext context,IconData icon,String text){
    return Row(mainAxisSize:MainAxisSize.min,children:[Icon(icon,size:14,color:Theme.of(context).colorScheme.primary),const SizedBox(width:4),Text(text,style:Theme.of(context).textTheme.labelSmall)]);
  }
  Widget _empty(BuildContext context,String title,String subtitle){
    final s=Theme.of(context).colorScheme;
    return Container(width:double.infinity,padding:const EdgeInsets.all(16),decoration:BoxDecoration(color:s.surfaceContainerHighest,borderRadius:BorderRadius.circular(14),border:Border.all(color:s.outlineVariant)),child:Column(children:[const Icon(Icons.psychology_alt_outlined,size:29),const SizedBox(height:7),Text(title,style:const TextStyle(fontWeight:FontWeight.w700)),const SizedBox(height:4),Text(subtitle,textAlign:TextAlign.center,style:Theme.of(context).textTheme.bodySmall)]));
  }
}
