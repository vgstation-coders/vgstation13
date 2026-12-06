#define ACT_REPLACE      /datum/speech_filter_action/replace
#define ACT_PICK_REPLACE /datum/speech_filter_action/pick_replace
#define GENERIC_INSULT_WORDS "\\b(asshole|comdom|shitter|shitler|retard|dipshit|dipshit|greyshirt|security|shitcurity)"

/datum/speech_filter
	// REGEX OH BOY
	// orig -> /datum/SFA
	var/list/expressions=list()

// Simple replacements. (ass -> butt) => s/ass/butt/
/datum/speech_filter/proc/addReplacement(var/orig,var/replacements , var/case_sensitive=0)
	orig        = replacetext(orig,       "/","\\/")
	return addExpression(orig,ACT_REPLACE, replacements, flags = "[case_sensitive?"":"i"]g")

/datum/speech_filter/proc/addPickReplacement(var/orig,var/list/replacements, var/case_sensitive=0)
	orig        = replacetext(orig,"/","\\/")
	return addExpression(orig,ACT_PICK_REPLACE,replacements, flags = "[case_sensitive?"":"i"]g")

/datum/speech_filter/proc/addWordReplacement(var/orig,var/replacement, var/case_sensitive=0)
	return addReplacement("\\b[orig]\\b",replacement, case_sensitive)

/datum/speech_filter/proc/addCallback(var/orig,var/callback,var/list/arguments)
	return addExpression(orig,callback,arguments)

/datum/speech_filter/proc/addExpression(var/orig,var/action,var/list/replacetext, var/flags)
	expressions[orig]=new action(orig,replacetext,flags)
	return orig

/datum/speech_filter/proc/rmExpression(var/key)
	expressions[key]=null

/datum/speech_filter/proc/FilterSpeech(var/msg)
	if(expressions.len)
		for(var/key in expressions)
			var/datum/speech_filter_action/SFA = expressions[key]
#ifdef SAY_DEBUG
			say_testing(world, "speech filter run on <br>[msg], name is [SFA.expr.name], flags are [SFA.expr.flags]")
#endif
			if(SFA && !SFA.broken)
				msg = SFA.Run(msg)
	return msg

#undef ACT_REPLACE

/datum/speech_filter_action
	var/regex/expr
	var/str_expr
	var/broken = 0
	var/replacements

/datum/speech_filter_action/New(var/orig, var/replace, var/flags)
	str_expr = orig
	replacements = replace
	expr = regex(orig, flags)

/datum/speech_filter_action/proc/Run(var/text)
	return "[type] has not overrode run()."

/////////////////////////////
// REPLACE ACTION
/////////////////////////////
/datum/speech_filter_action/replace

/datum/speech_filter_action/replace/Run(var/text)
	var/ret = expr.Replace(text, replacements)
	if(ret)
		return ret
	return text

/////////////////////////////
// PICK REPLACE ACTION
/////////////////////////////
/datum/speech_filter_action/pick_replace

/datum/speech_filter_action/pick_replace/Run(var/text)
	expr.index = 1
	while(expr.Find(text, expr.index))
		var/repl   = pick(replacements)
		text       = copytext(text, 1, expr.index) + repl + copytext(text, expr.index + length(expr.match))
		expr.index = expr.index + length(repl)
	return text

/////////////////////////////
// ALL THE SPEECH FILTERS NOW
/////////////////////////////

// TAJARANS
/datum/speech_filter/tajaran
	expressions = list()

/datum/speech_filter/tajaran/New()
	// Combining all the worst shit the world has ever offered.

	// Note: Comes BEFORE other stuff.
	// Trying to remember all the stupid fucking furry memes is hard
	addPickReplacement(GENERIC_INSULT_WORDS,
		list(
			"silly rabbit",
			"sandwich", // won't work too well with plurals OH WELL
			"recolor",
			"party pooper"
		)
	)
	addWordReplacement("me","meow")
	addWordReplacement("I","meow") // Should replace with player's first name.
	addReplacement("fuck","yiff")
	addReplacement("shit","scat")
	addReplacement("scratch","scritch")
	addWordReplacement("(help|assist)\\smeow","kill meow") // help me(ow) -> kill meow
	addPickReplacement("god",list("gosh","golly"))
	addPickReplacement("(ass|butt)", list("rump", "tush", "behind", "rear"))

// FELINIDS - ported from the LingoJam "Catgirl Speech" translator.
// Rule order matches the translator: phrases -> whole words -> intraword -> punctuation.
/datum/speech_filter/felinid
	expressions = list()
	var/list/phrase_rules = list()
	var/list/word_rules = list()
	var/list/intraword_rules = list()
	var/list/intraword_space_rules = list()
	var/list/punctuation_rules = list()

/datum/speech_filter/felinid/New()
	// 1. Phrases (whole-phrase, before words).
	phrase_rules += list(list(regex("going to", "ig"), "gonnya"))
	phrase_rules += list(list(regex("about to", "ig"), "boutya"))
	phrase_rules += list(list(regex("give me", "ig"), "gibme"))

	// 2. Whole words, with a capitalized variant for each.
	var/list/words = list(
		"accuses" = "accyuzhesh",
		"against" = "againsht",
		"aren't" = "awen't",
		"but" = "bwut",
		"damn" = "dam",
		"don't" = "down't",
		"even" = "evin",
		"far" = "faw",
		"haven't" = "haben",
		"havent" = "haben",
		"he's" = "he'zh",
		"is" = "izh",
		"isn't" = "izhn'l",
		"it's" = "it'sh",
		"me" = "mew",
		"mustn't" = "mushtn",
		"one" = "wun",
		"ones" = "wunzh",
		"only" = "onwy",
		"president" = "pwezhiden",
		"presidents" = "pwezhidensh",
		"pronounce" = "pwonyounshe",
		"pronounced" = "pwonyounshed",
		"pronounces" = "pwonyounshes",
		"pronouncing" = "pwonyounshin",
		"purpose" = "puwposhe",
		"purposeful" = "puwposhefuw",
		"purposefully" = "puwposhefuwwy",
		"purposefulness" = "puwposhefuwnessh",
		"purposes" = "puwposhezh",
		"purposing" = "puwposhin",
		"relationship" = "wewationship",
		"she's" = "she'zh",
		"since" = "sinshe",
		"small" = "shmol",
		"the" = "da",
		"then" = "den",
		"they're" = "dey'we",
		"theyre" = "deywe",
		"think" = "tink",
		"thinking" = "tinkin",
		"thinks" = "tinksh",
		"want" = "wan",
		"what" = "wat",
		"won't" = "won",
		"wouldn't" = "wouwldn",
		"love" = "lub",
		"myself" = "maishewf"
	)
	for(var/orig in words)
		word_rules += list(list(regex("\\b[orig]\\b", "g"), words[orig]))
		word_rules += list(list(regex("\\b[capitalize(orig)]\\b", "g"), capitalize(words[orig])))
	// Capitalized forms the translator carries in its intraword list.
	word_rules += list(list(regex("\\bYou\\b", "g"), "Nyu"))
	word_rules += list(list(regex("\\bNo\\b", "g"), "Nyo"))
	word_rules += list(list(regex("\\bMy\\b", "g"), "Mai"))

	// 3. Intraword, longest-context-first in each family.
	var/list/intraword = list(
		"ca" = "cya",
		"no" = "nyo",
		"na" = "nya",
		"ra" = "wa",
		"re" = "we",
		"ri" = "wi",
		"ro" = "wo",
		"ru" = "wu",
		"la" = "wa",
		"le" = "we",
		"lo" = "wo",
		"lu" = "wu",
		"ali" = "awi",
		"eli" = "ewi",
		"ili" = "iwi",
		"oli" = "owi",
		"uli" = "uwi",
		"rl" = "wl",
		"wr" = "w",
		"st" = "sht",
		"sp" = "shp",
		"ns " = "nzh ",
		"ns" = "nsh",
		"nu" = "nyu",
		"you" = "nyu",
		" yeah" = " yah",
		" yah" = " ya",
		" ya" = " yes",
		" yes" = " yea",
		"nce" = "nse",
		"ese " = "ezhe ",
		"of" = "owf",
		"hi " = "hai ",
		"se " = "she ",
		"some" = "sum",
		"awe" = "awh",
		"aw" = "awh",
		"aw " = "ah ",
		"er " = "ahz ",
		"as " = "ash ",
		" see" = " shee",
		"ts" = "tsh",
		"ood" = "oowd",
		"ude" = "uwde",
		"ten " = "tin ",
		"ing " = "in ",
		"by" = "bai",
		"bye" = "bai",
		"nda" = "nya",
		"nde" = "nye",
		"ndi" = "nyi",
		"ndo" = "nyo",
		"ndu" = "nyu",
		"thu" = "tu",
		"ath" = "af",
		"eth" = "ef",
		"ooth" = "oof",
		"ka" = "kya",
		"ki" = "kyi",
		"ko" = "kyo",
		"ku" = "kyu",
		"du" = "dyu",
		"to" = "tyo",
		" do " = " dyu ",
		"ace " = "aype ",
		"ake" = "ayke",
		"orn" = "own",
		"ld" = "wd",
		"and" = "an",
		"ll" = "ww",
		"rr" = "ww",
		"this " = "dish ",
		"sq" = "shq",
		" ok " = " oki ",
		" okay" = " oki",
		"them" = "dem",
		"for" = "fow",
		"four" = "fouw",
		"ir" = "iw",
		"cu" = "cyu",
		"nci" = "nshi",
		"use" = "uzhe",
		"used" = "uzhed",
		"cs" = "csh",
		"sis" = "sish",
		"rs" = "ws",
		"ers " = "ahz ",
		"el" = "ew",
		"oth" = "owf",
		"or" = "ow",
		"ves" = "vez",
		"ning" = "nin",
		"zz" = "zzh",
		"my" = "mai",
		"ci" = "shi",
		"so" = "sho",
		"ma" = "mwa",
		"yse" = "yshe",
		"ctu" = "cshu",
		"just" = "jus",
		"cce" = "cshe",
		"ndl" = "nydl",
		"lg" = "wg",
		"ear" = "eaw",
		"yth" = "yt",
		"oes" = "oezh",
		"rn" = "wn",
		"nne" = "nnye",
		"sed " = "shed ",
		"ort" = "owt",
		"ja" = "jya",
		"je" = "jye",
		"jo" = "jyo",
		"ju" = "jyu",
		"ben" = "bwen",
		"lt" = "wt",
		"moo" = "mwoo",
		"mu" = "mwu",
		"sel" = "shew",
		" se" = " she",
		"fer" = "fuw",
		"x" = "ks"
	)
	for(var/orig in intraword)
		if(findtext(orig, " "))
			intraword_space_rules += list(list(regex(orig, "ig"), intraword[orig]))
		else
			intraword_rules += list(list(regex(orig, "ig"), intraword[orig]))

	// 4. Punctuation (the translator's comma rule is broken, so it is not ported).
	punctuation_rules += list(list(regex("\\.", "g"), ", nya~"))
	punctuation_rules += list(list(regex("\\!", "g"), ", nyan~!"))
	punctuation_rules += list(list(regex("\\?", "g"), ", nya?"))
	punctuation_rules += list(list(regex(";", "g"), "; nya"))

//The intraword rules match case-insensitively but carry lowercase replacements, so shouting
//"DISGUSTING" came out "DISGUshtING". Carry the matched text's case over to the replacement:
//ALL CAPS stays ALL CAPS, a capitalized match stays capitalized.
/datum/speech_filter/felinid/proc/replace_keep_case(var/regex/R, var/text, var/replacement)
	var/out = ""
	var/last = 1
	var/pos = 1
	while(pos <= length(text) && R.Find(text, pos))
		var/match = R.match
		var/idx = R.index
		if(!length(match))
			pos = idx + 1
			continue
		out += copytext(text, last, idx)
		var/matched_upper = (match == uppertext(match)) && (match != lowertext(match))
		var/rep = replacement
		if(matched_upper)
			var/letters = 0
			for(var/i in 1 to length(match))
				if(uppertext(copytext(match, i, i + 1)) != lowertext(copytext(match, i, i + 1)))
					letters++
			var/shouting = letters > 1
			if(!shouting) //A lone capital: shout only if the neighbouring letters are capitals too.
				var/before = idx > 1 ? copytext(text, idx - 1, idx) : ""
				var/after = copytext(text, idx + length(match), idx + length(match) + 1)
				shouting = (before && before == uppertext(before) && before != lowertext(before)) || (after && after == uppertext(after) && after != lowertext(after))
			rep = shouting ? uppertext(replacement) : capitalize(replacement)
		else if(uppertext(copytext(match, 1, 2)) == copytext(match, 1, 2) && lowertext(copytext(match, 1, 2)) != copytext(match, 1, 2))
			rep = capitalize(replacement)
		out += rep
		last = idx + length(match)
		pos = max(R.next, idx + 1)
	out += copytext(text, last)
	return out

/datum/speech_filter/felinid/FilterSpeech(var/msg)
	//The stock sequential FilterSpeech would run the intraword rules over the output of
	//whole-word rules as well (love -> lub -> wub). The reference translator does not
	//re-scan whole words, so each token is processed once: a whole-word hit is final,
	//otherwise the intraword rules are applied to it.
	//Whisper runs treat_speech three times, so revert our own suffixes before
	//re-applying them: otherwise the inserted punctuation gets suffixed again.
	while(findtext(msg, ", nyan~!"))
		msg = replacetext(msg, ", nyan~!", "!")
	while(findtext(msg, ", nya?"))
		msg = replacetext(msg, ", nya?", "?")
	while(findtext(msg, ", nya~"))
		msg = replacetext(msg, ", nya~", ".")

	var/regex/R
	for(var/list/rule in phrase_rules)
		R = rule[1]
		var/phrase_result = R.Replace(msg, rule[2])
		if(phrase_result)
			msg = phrase_result

	var/list/outtokens = list()
	var/newtoken
	for(var/token in splittext(msg, " "))
		var/word_matched = FALSE
		for(var/list/rule in word_rules)
			R = rule[1]
			newtoken = R.Replace(token, rule[2])
			if(newtoken && newtoken != token)
				token = newtoken
				word_matched = TRUE
				break
		if(!word_matched)
			for(var/list/rule in intraword_rules)
				token = replace_keep_case(rule[1], token, rule[2])
		outtokens += token

	msg = jointext(outtokens, " ")
	//Space-bearing intraword rules need the whole message, not a single token.
	for(var/list/rule in intraword_space_rules)
		msg = replace_keep_case(rule[1], msg, rule[2])
	for(var/list/rule in punctuation_rules)
		R = rule[1]
		var/punct_result = R.Replace(msg, rule[2])
		if(punct_result)
			msg = punct_result
	return msg

// LIZARDS-SS-S
/datum/speech_filter/unathi
	expressions = list()

/datum/speech_filter/unathi/New()
	addReplacement("s", "s-s", 1) //not using stutter("s") because it likes adding more s's.
	addReplacement("s-ss-s", "ss-ss", 1) //asshole shows up as ass-sshole
	addReplacement("S", "S-S", 1) //not using stutter("s") because it likes adding more s's.
	addReplacement("S-SS-S", "SS-SS", 1) //asshole shows up as ass-sshole

// INZECTOIDZ
/datum/speech_filter/insectoid
	expressions = list()

/datum/speech_filter/insectoid/New()
	addReplacement("s", "z", 1) //stolen from plasman code if it borks.
	addReplacement("S", "Z", 1) //stolen from plasman code if it borks.

// HONK
/datum/speech_filter/cluwne
	expressions = list()

/datum/speech_filter/cluwne/New()
	addPickReplacement(GENERIC_INSULT_WORDS,
	list(
		"honker",
		"fun police",
		"unfun",
	))
	// HELP THEY'RE KILLING ME
	// FINALLY THEY'RE TICKLING ME
	var/tickle_prefixes="\\b(kill+|murder|beat|wound|hurt|harm)"
	addReplacement("[tickle_prefixes]ing","tickling")
	addReplacement("[tickle_prefixes]ed", "tickled")
	addReplacement(tickle_prefixes,       "tickle")

	addReplacement("h\[aei\]lp\\s+me","end my show")
	addReplacement("h\[aei\]lp\\s+him","end his show")
	addReplacement("h\[aei\]lp\\s+her","end her show")
	addReplacement("h\[aei\]lp\\s+them","end their show")
	addReplacement("h\[aei\]lp\\s+(\[^\\s\]+)","end $1's show")
	addReplacement("^h\[aei\]lp.*","END THE SHOW")

// CHAVS, INNIT
/datum/speech_filter/chav
	expressions = list()

/datum/speech_filter/chav/New()
	// Now, finally regex
	addReplacement("dick","prat")
	addReplacement("comdom","knob'ead")
	addReplacement("looking at","gawpin' at")
	addReplacement("\\b(good|nice|wonderful|cool|epic|great)","bangin'")
	addWordReplacement("man","mate")
	addPickReplacement("friend",list("mate","bruv","bledrin","fam"))
	addReplacement("what","wot")
	addReplacement("drink","wet")
	addWordReplacement("get","giz")
	addReplacement("no thanks","wuddent fukken do one")
	addReplacement("\\b(don't know|dunno)","don't bleedin knaw")
	addReplacement("\\b(isn't|ain't)\\sit","innit")
	addPickReplacement("\\b(very|absolutely|completely|utterly|totally)",list("well","right","proper"))
	addPickReplacement("\\b(retard|dumbass|idiot|moron)",list("spastic","spazzer","mong","bell-end"))
	addWordReplacement("no","naw")
	addReplacement("robust","chin")
	addWordReplacement("hi","how what how")
	addReplacement("hello","sup bruv")
	addWordReplacement("\\b(murder|kill)","bang")
	addReplacement("windows","windies")
	addReplacement("window","windy")
	addWordReplacement("break","do")
	addWordReplacement("your","yer")
	addWordReplacement("\\b(sec|security|shitcurity)","coppers")
	//addReplacement("?",", innit?")

// BORK BORK BORK
/datum/speech_filter/swedish
	expressions = list()

/datum/speech_filter/swedish/New()
	addReplacement("(ow|oh|ou|oa|au)","er",1)
	addReplacement("(OW|OH|OU|OA|AU)","ER",1)
	addReplacement("w","v",1)
	addReplacement("W","V",1)

// How nice
/datum/speech_filter/smile
	expressions = list()

/datum/speech_filter/smile/New()
//Time for a friendly game of SS13
	addWordReplacement("stupid","smart")
	addWordReplacement("retard","genius")
	addWordReplacement("unrobust","robust")
	addReplacement("dumb","smart")
	addWordReplacement("awful","great")
	addPickReplacement("gay",list("nice","ok","alright"))
	addPickReplacement("\\b(horrible|terrifying)",list("fun","pleasant","lovely","wonderful"))
	addWordReplacement("terrible","terribly fun")
	addWordReplacement("gross","cool")
	addWordReplacement("disgusting","amazing")
	addWordReplacement("loser","winner")
	addWordReplacement("useless","useful")
	addWordReplacement("oh god","cheese and crackers")
	addWordReplacement("jesus","gee wiz")
	addWordReplacement("weak","strong")
	addWordReplacement("\\b(fuck you|i hate you|kill yourself|go die)","you're mean")
	addWordReplacement("kill","hug")
	addReplacement("murder","tease")
	addWordReplacement("ugly","beutiful")
	addWordReplacement("douchbag","nice guy")
	addReplacement("whore","lady")
	addWordReplacement("nerd","smart guy")
	addWordReplacement("moron","fun person")
	addWordReplacement("\\b(SINGULOOSE|PLASMAFLOOD|PLASMAFLUBB)","PERFECTLY NORMAL STATION")
	addWordReplacement("IT'S \\b(ROGUE|LOOSE)","EVERYTHING IS FINE")
	addWordReplacement("\\b(ROGUE|ROUGE|LOOSE)","FINE")
	addWordReplacement("rape","hug fight")
	addWordReplacement("idiot","genius")
	addReplacement("fat","thin")
	addWordReplacement("beer","water with ice")
	addWordReplacement("drink","water")
	addWordReplacement("\\b(feminist|feminazi|SJW|social justice warrior)","empowered woman")
	addPickReplacement("fag", list("fig", "friend"))
	addWordReplacement("tranny","felinid")
	addWordReplacement("trannies","felinids")
	addReplacement("\\b(shit|crap)","poo")
	addReplacement("slut","tease")
	addReplacement("ass","butt")
	addPickReplacement("damn",list("darn","dang"))
	addReplacement("hell","heck")
	addReplacement("fuck","gently caress")
	addWordReplacement("\\b(penis|cunt|vagina|cock)","privates")
	addReplacement("dick","jerk")
	addReplacement("tits","mammary glands") //now all the 7 dirty words are filtered

// WHOA MAMA
/datum/speech_filter/elvis
	expressions = list()

/datum/speech_filter/elvis/New()
	addWordReplacement("im not","I ain't")
	addWordReplacement("i'm not","I aint")
	addPickReplacement("girl",list("honey","baby","baby doll"))
	addPickReplacement("man",list("son", "buddy", "brother", "pal", "friendo"))
	addWordReplacement("out of","outta")
	addWordReplacement("\\b(thank you|thanks)","thank you, thank you very much")
	addWordReplacement("what are you","whatcha")
	addWordReplacement("what do you","whaddya")
	addPickReplacement("yes",list("sure", "yea", "sure thing", "that's right"))
	addWordReplacement(GENERIC_INSULT_WORDS,"square")
	addWordReplacement("valids","kicks")
	addReplacement("\\b(v|p)ox","bird")
	addReplacement("\\b(insectoid|insect)","bug")

// OLE!
/datum/speech_filter/luchador
	expressions = list()

/datum/speech_filter/luchador/New()
	addWordReplacement("captain", "CAPITÁN")
	addWordReplacement("station", "ESTACIÓN")
	addWordReplacement("sir", "SEÑOR")
	addPickReplacement("the", list("el","la"))
	addWordReplacement("my", "mi")
	addWordReplacement("is", "es")
	addWordReplacement("it's", "es")
	addWordReplacement("friend", "amigo")
	addWordReplacement("buddy", "amigo")
	addWordReplacement("hello", "hola")
	addWordReplacement("hot", " caliente")
	addWordReplacement("very ", "muy")
	addWordReplacement("sword", "espada")
	addWordReplacement("library", "biblioteca")
	addWordReplacement("traitor", "traidor")
	addWordReplacement("wizard", "mago")
