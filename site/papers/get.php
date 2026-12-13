<?php
/*
 * Hands a whitepaper to a visitor who has said who they are.
 *
 * The owner, 2026-12-11, of "Who Does AI Recommend? Whitepaper Volume 1":
 * "build gate (remember this all has to be mind blowingly tech-forward while
 * still feeling and operating the same way(s) they are accustomed to".
 * What a visitor meets is the form they know (name, work email, firm). What
 * is new is that the paper arrives on the page at once, made out to them.
 *
 * A paper is a PDF in sa-papers/, one level above the web root, where the web
 * cannot reach it. It is given out here and nowhere else.
 *
 *   POST {paper, name, email, firm}   keeps the lead in sa-leads/papers.jsonl,
 *                                     mails the owner a notice, and marks this
 *                                     browser with a signed cookie.
 *   GET  ?paper=ID&who=1              says whether this browser is already
 *                                     marked, and for whom, so a returning
 *                                     reader is not asked twice.
 *   GET  ?paper=ID                    the PDF, to a marked browser only.
 *
 * The cookie is signed with a key this endpoint makes for itself the first
 * time it runs (sa-leads/paper-key, never in the repository), so one cannot
 * be made up. It holds the name and firm the copy is made out to, never the
 * email.
 *
 * If the PDF is not on the host, a request is still kept and the notice tells
 * the owner to send the paper by hand; the page says it is on its way.
 */
declare(strict_types=1);

require __DIR__ . '/../lib/leads.php';

// id => what the paper is called in the notice. An id is also its file name.
const PAPERS = [
    'who-does-ai-recommend-v1' => 'Who Does AI Recommend? Whitepaper Volume 1',
];
const PAPER_COOKIE = 'sa_paper';
const PAPER_DAYS = 90;

function paper_home(): string
{
    return dirname((string)($_SERVER['DOCUMENT_ROOT'] ?? __DIR__));
}

function paper_file(string $id): string
{
    $f = paper_home() . '/sa-papers/' . $id . '.pdf';
    return is_file($f) && is_readable($f) && filesize($f) > 1000 ? $f : '';
}

// The signing key: made once, kept beside the leads, readable by this account alone.
function paper_key(): string
{
    $dir = paper_home() . '/sa-leads';
    $f = $dir . '/paper-key';
    $k = (string)@file_get_contents($f);
    if (strlen($k) >= 32) {
        return $k;
    }
    if (!is_dir($dir) && !@mkdir($dir, 0700, true) && !is_dir($dir)) {
        return '';
    }
    $k = bin2hex(random_bytes(32));
    $old = umask(0077);
    // "x": if another request made the key in the meantime, theirs stands.
    $h = @fopen($f, 'x');
    if ($h !== false) {
        fwrite($h, $k);
        fclose($h);
    }
    umask($old);
    $k = (string)@file_get_contents($f);
    return strlen($k) >= 32 ? $k : '';
}

function paper_b64(string $s): string
{
    return rtrim(strtr(base64_encode($s), '+/', '-_'), '=');
}

function paper_mark(string $id, string $name, string $firm): void
{
    $key = paper_key();
    if ($key === '') {
        return;
    }
    $body = paper_b64((string)json_encode(['p' => $id, 'n' => $name, 'f' => $firm, 't' => time()], JSON_UNESCAPED_UNICODE));
    $https = (($_SERVER['HTTPS'] ?? '') !== '' && $_SERVER['HTTPS'] !== 'off') || ($_SERVER['HTTP_X_FORWARDED_PROTO'] ?? '') === 'https';
    setcookie(PAPER_COOKIE, $body . '.' . hash_hmac('sha256', $body, $key), [
        'expires' => time() + PAPER_DAYS * 86400,
        'path' => '/papers/',
        'secure' => $https,
        'httponly' => true,
        'samesite' => 'Lax',
    ]);
}

// Who this browser's copy is made out to, or null when it is not marked for this paper.
function paper_known(string $id): ?array
{
    $c = (string)($_COOKIE[PAPER_COOKIE] ?? '');
    if ($c === '' || strlen($c) > 2000 || substr_count($c, '.') !== 1) {
        return null;
    }
    [$body, $sig] = explode('.', $c);
    $key = paper_key();
    if ($key === '' || !hash_equals(hash_hmac('sha256', $body, $key), $sig)) {
        return null;
    }
    $d = json_decode((string)base64_decode(strtr($body, '-_', '+/'), true), true);
    if (!is_array($d) || ($d['p'] ?? '') !== $id || (int)($d['t'] ?? 0) < time() - PAPER_DAYS * 86400) {
        return null;
    }
    return ['name' => lead_text($d['n'] ?? '', 120), 'firm' => lead_text($d['f'] ?? '', 160)];
}

header('Cache-Control: private, no-store');
header('X-Robots-Tag: noindex');

if (($_SERVER['REQUEST_METHOD'] ?? '') === 'GET') {
    $id = lead_text($_GET['paper'] ?? '', 60);
    if (!isset(PAPERS[$id])) {
        lead_out(404, ['ok' => false, 'error' => 'no such paper']);
    }
    $who = paper_known($id);
    $file = paper_file($id);
    if (isset($_GET['who'])) {
        lead_out(200, ['ok' => true, 'known' => $who !== null, 'name' => $who['name'] ?? '', 'firm' => $who['firm'] ?? '', 'ready' => $file !== '']);
    }
    if ($who === null) {
        lead_out(403, ['ok' => false, 'error' => 'ask first']);
    }
    if ($file === '') {
        lead_out(503, ['ok' => false, 'error' => 'not here yet']);
    }
    header('Content-Type: application/pdf');
    header('Content-Length: ' . filesize($file));
    header('Content-Disposition: attachment; filename="' . $id . '.pdf"');
    header('X-Content-Type-Options: nosniff');
    readfile($file);
    exit;
}

$in = lead_request();
$id = lead_text($in['paper'] ?? '', 60);
if (!isset(PAPERS[$id])) {
    lead_out(404, ['ok' => false, 'error' => 'no such paper']);
}
$who = lead_person($in);
$file = paper_file($id);
$lead = [
    'at' => $who['at'],
    'paper' => $id,
    'name' => $who['name'],
    'email' => $who['email'],
    'firm' => $who['firm'],
    'given' => $file !== '',
    'utm_source' => $who['utm_source'],
    'utm_medium' => $who['utm_medium'],
    'utm_campaign' => $who['utm_campaign'],
    'via' => $who['via'],
    'referrer' => $who['referrer'],
    'landing' => $who['landing'],
];
lead_keep('papers.jsonl', $lead);

lead_notice(
    'Whitepaper: ' . ($lead['firm'] !== '' ? $lead['firm'] : $lead['name']),
    [
        'Paper:   ' . PAPERS[$id],
        'Name:    ' . $lead['name'],
        'Email:   ' . $lead['email'],
        'Firm:    ' . ($lead['firm'] !== '' ? $lead['firm'] : '(not given)'),
        'Arrived: ' . lead_arrived($lead),
        'When:    ' . $lead['at'],
        '',
        $file !== ''
            ? 'They were handed the paper on the page, made out to them. Nothing was emailed to them.'
            : 'THE PAPER IS NOT ON THE HOST, so they were told you will send it. Reply to this notice with the PDF attached.',
        '',
        'Every request is also kept on the host in sa-leads/papers.jsonl.',
    ],
    $lead['email']
);

paper_mark($id, $lead['name'], $lead['firm']);
lead_out(200, ['ok' => true, 'ready' => $file !== '', 'name' => $lead['name'], 'firm' => $lead['firm']]);
