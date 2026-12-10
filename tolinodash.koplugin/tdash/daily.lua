--[[--
Zitat oder Wort des Tages. Alles ist lokal gespeichert, braucht also kein Netz.
]]

local M = {}

M.QUOTES = {
    { "Es ist nicht wenig Zeit, die wir haben, sondern viel Zeit, die wir nicht nutzen.", "Seneca" },
    { "Wo kämen wir hin, wenn alle sagten, wo kämen wir hin, und niemand ginge, um zu sehen, wohin wir kämen, wenn wir gingen.", "Kurt Marti" },
    { "Es gibt nichts Gutes, ausser man tut es.", "Erich Kästner" },
    { "Man reist nicht, um anzukommen, sondern um zu reisen.", "Johann Wolfgang von Goethe" },
    { "Es ist nicht genug zu wissen, man muss auch anwenden.", "Johann Wolfgang von Goethe" },
    { "Der Mensch ist nur da ganz Mensch, wo er spielt.", "Friedrich Schiller" },
    { "Die Grenzen meiner Sprache bedeuten die Grenzen meiner Welt.", "Ludwig Wittgenstein" },
    { "Nicht die Dinge selbst beunruhigen die Menschen, sondern ihre Urteile über die Dinge.", "Epiktet" },
    { "Das Glück deines Lebens hängt von der Beschaffenheit deiner Gedanken ab.", "Marc Aurel" },
    { "Ohne Musik wäre das Leben ein Irrtum.", "Friedrich Nietzsche" },
    { "Phantasie ist wichtiger als Wissen.", "Albert Einstein" },
    { "Das Schönste, was wir erleben können, ist das Geheimnisvolle.", "Albert Einstein" },
    { "Humor ist der Knopf, der verhindert, dass uns der Kragen platzt.", "Joachim Ringelnatz" },
    { "Wer nichts weiss, muss alles glauben.", "Marie von Ebner-Eschenbach" },
    { "Es muss anders werden, wenn es gut werden soll.", "Georg Christoph Lichtenberg" },
    { "Wer kämpft, kann verlieren. Wer nicht kämpft, hat schon verloren.", "Bertolt Brecht" },
    { "Wer A sagt, der muss nicht B sagen. Er kann auch erkennen, dass A falsch war.", "Bertolt Brecht" },
    { "Glück ist das Einzige, was sich verdoppelt, wenn man es teilt.", "Albert Schweitzer" },
    { "Ein Tag ohne Lächeln ist ein verlorener Tag.", "Charlie Chaplin" },
    { "Geduld ist bitter, aber ihre Frucht ist süss.", "Jean-Jacques Rousseau" },
    { "Alle Menschen sind klug – die einen vorher, die anderen nachher.", "Voltaire" },
    { "Die Welt ist ein Buch. Wer nie reist, sieht nur eine Seite davon.", "Augustinus" },
    { "Wer will, dass die Welt so bleibt, wie sie ist, der will nicht, dass sie bleibt.", "Erich Fried" },
    { "Es ist besser, ein kleines Licht anzuzünden, als über die Dunkelheit zu klagen.", "Konfuzius zugeschrieben" },
    { "Was man lernen muss, um es zu tun, das lernt man, indem man es tut.", "Aristoteles" },
    { "Wir können den Wind nicht ändern, aber die Segel anders setzen.", "Sprichwort" },
    { "Die beste Zeit, einen Baum zu pflanzen, war vor zwanzig Jahren. Die nächstbeste ist jetzt.", "Sprichwort" },
    { "Wenn der Wind der Veränderung weht, bauen die einen Mauern und die anderen Windmühlen.", "Sprichwort aus China" },
    { "In der Ruhe liegt die Kraft.", "Sprichwort" },
    { "Gut Ding will Weile haben.", "Sprichwort" },
    { "Morgenstund hat Gold im Mund.", "Sprichwort" },
    { "Der Worte sind genug gewechselt, lasst mich auch endlich Taten sehn!", "Goethe, Faust" },
    { "Wer sich nicht bewegt, spürt seine Fesseln nicht.", "Rosa Luxemburg" },
    { "Am Ende wird alles gut. Wenn es nicht gut wird, ist es noch nicht das Ende.", "Oscar Wilde zugeschrieben" },
    { "Die Zeit verweilt lange genug für denjenigen, der sie nutzen will.", "Leonardo da Vinci" },
    { "Es ist schwieriger, eine vorgefasste Meinung zu zerstören als ein Atom.", "Albert Einstein" },
    { "Freude, die wir geben, kehrt ins eigene Herz zurück.", "Sprichwort" },
    { "Leben ist das, was passiert, während du eifrig dabei bist, andere Pläne zu machen.", "John Lennon" },
    { "Auch aus Steinen, die einem in den Weg gelegt werden, kann man Schönes bauen.", "Goethe zugeschrieben" },
    { "Wer immer nur das tut, was er schon kann, bleibt immer das, was er schon ist.", "Sprichwort" },
}

M.WORDS = {
    { "Seegfrörni", "Wenn der ganze Bodensee zufriert. Zuletzt 1963." },
    { "Bise", "Kalter, trockener Wind aus Nordost." },
    { "Föhn", "Warmer, trockener Fallwind von den Alpen." },
    { "Hudelwetter", "Nasses, garstiges Wetter." },
    { "Gfrörli", "Jemand, der schnell friert." },
    { "Znüni", "Kleine Zwischenmahlzeit am Vormittag." },
    { "Zvieri", "Kleine Zwischenmahlzeit am Nachmittag." },
    { "Gwunder", "Neugier. «Ich bi gwundrig.»" },
    { "schnäderfräsig", "Wählerisch beim Essen." },
    { "Chrüsimüsi", "Ein grosses Durcheinander." },
    { "Gnusch", "Gewirr, Durcheinander, zum Beispiel bei Kabeln." },
    { "Fürobe", "Feierabend." },
    { "gäbig", "Praktisch, handlich." },
    { "Glungge", "Pfütze." },
    { "Pfnüsel", "Schnupfen." },
    { "Nastuech", "Taschentuch." },
    { "Gümmeler", "Rennvelofahrer." },
    { "Rüebli", "Karotte." },
    { "Anke", "Butter." },
    { "Bölle", "Zwiebel." },
    { "Chuchichäschtli", "Küchenschrank. Der Klassiker zum Üben." },
    { "Gspänli", "Kamerad, Spielfreund." },
    { "Fägnäscht", "Lebhaftes, unruhiges Kind." },
    { "Lismer", "Gestrickter Pullover." },
    { "Grümpel", "Gerümpel, alter Kram." },
    { "Schwumm", "Ein kurzes Bad. «Gömmer en Schwumm in See?»" },
    { "Pfupf", "Schwung, Energie." },
    { "Schmutzli", "Begleiter des Samichlaus." },
    { "Grittibänz", "Hefeteig-Männchen zum Samichlaustag." },
    { "Guetzli", "Kleines Gebäck, Plätzchen." },
}

local function day_number(now)
    local t = os.date("*t", now)
    return t.year * 366 + t.yday
end

--- mode: "zitat", "wort" oder "abwechselnd" (Standard)
-- Rückgabe: { kind = "Zitat"|"Wort des Tages", text = ..., by = ... }
function M.pick(now, mode)
    mode = mode or "abwechselnd"
    local n = day_number(now)
    local word = mode == "wort" or (mode == "abwechselnd" and n % 2 == 1)
    if word then
        local w = M.WORDS[(math.floor(n / 2) * 7) % #M.WORDS + 1]
        return { kind = "Wort des Tages", word = w[1], text = w[2] }
    end
    local q = M.QUOTES[(math.floor(n / 2) * 11) % #M.QUOTES + 1]
    return { kind = "Zitat des Tages", text = q[1], by = q[2] }
end

--- Text in Zeilen mit höchstens `chars` Zeichen umbrechen.
function M.wrap(str, chars, max_lines)
    local lines, cur = {}, ""
    local function len(s) local _, n = s:gsub("[^\128-\191]", ""); return n end
    for word in str:gmatch("%S+") do
        if cur == "" then cur = word
        elseif len(cur) + 1 + len(word) <= chars then cur = cur .. " " .. word
        else table.insert(lines, cur); cur = word end
    end
    if cur ~= "" then table.insert(lines, cur) end
    if max_lines and #lines > max_lines then
        local cut = {}
        for i = 1, max_lines do cut[i] = lines[i] end
        cut[max_lines] = cut[max_lines] .. " …"
        lines = cut
    end
    return lines
end

return M
