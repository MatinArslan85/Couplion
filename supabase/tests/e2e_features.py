import json, urllib.request, urllib.error, uuid, datetime
U="https://mzfzlulzutxwzlhgohbq.supabase.co"; K="sb_publishable_3Kby7q6YDMdnjQSVqGF4fA_YvKbw1A7"
res=[]
def call(m,path,tok=None,body=None,h=None):
    hd={"apikey":K,"Content-Type":"application/json"}
    if tok: hd["Authorization"]="Bearer "+tok
    hd.update(h or {})
    r=urllib.request.Request(U+path,data=json.dumps(body).encode() if body is not None else None,headers=hd,method=m)
    try:
        with urllib.request.urlopen(r,timeout=30) as x: t=x.read().decode(); return x.status,(json.loads(t) if t else None)
    except urllib.error.HTTPError as e:
        t=e.read().decode()
        try: return e.code,json.loads(t)
        except: return e.code,t
def chk(name,ok,info=""): res.append((name,ok,info)); print(("PASS " if ok else "FAIL ")+name,info if not ok else "")
def login(e):
    s,b=call("POST","/auth/v1/token?grant_type=password",None,{"email":e,"password":"Tst-Pass-9271!"}); return b["access_token"] if s==200 else None
A=login("qa.a@couplion-test.dev"); B=login("qa.b@couplion-test.dev"); chk("login A,B",bool(A and B))
s,inv=call("POST","/rest/v1/rpc/create_invitation",A,{}); chk("A creates invitation",s==200 and inv.get("ok"),inv)
tok=inv["token"]
s,p=call("POST","/rest/v1/rpc/preview_invitation",B,{"p_token":tok}); chk("B previews",p.get("ok"),p)
s,ac=call("POST","/rest/v1/rpc/accept_invitation",B,{"p_token":tok}); chk("B accepts",ac.get("ok"),ac)
s,stA=call("POST","/rest/v1/rpc/my_pairing_state",A,{}); s,stB=call("POST","/rest/v1/rpc/my_pairing_state",B,{})
chk("both active same couple",stA.get("status")=="active" and stA.get("couple_id")==stB.get("couple_id"),(stA,stB))
C=stA["couple_id"]; ida=stA["partner"]["id"] if "partner" in stA else None
me_a=[x for x in [stB["partner"]["id"]]][0]; me_b=stA["partner"]["id"]
now=datetime.datetime.utcnow(); iso=lambda d:d.strftime("%Y-%m-%dT%H:%M:%SZ")
RET={"Prefer":"return=representation"}
day=datetime.date.today().isoformat(); fut=iso(now+datetime.timedelta(days=2)); past_ok=iso(now+datetime.timedelta(seconds=40))
def rpc(n,t,b=None): return call("POST","/rest/v1/rpc/"+n,t,b if b is not None else {})[1]
# love notes
nid=str(uuid.uuid4())
s,r=call("POST","/rest/v1/love_notes?select=id",A,{"id":nid,"couple_id":C,"title":"Sürpriz","body":"gizli mətn","unlock_at":fut},RET); chk("A creates locked love note",s==201,r)
l=rpc("list_love_notes",B); n=[x for x in l.get("notes",[]) if x["id"]==nid]; chk("B sees note but body hidden",bool(n) and n[0]["body"] is None and not n[0]["unlocked"],l)
s,r=call("GET","/rest/v1/love_notes?select=body",B); chk("B direct select denied (0 rows)",r==[],r)
l=rpc("list_love_notes",A); chk("A sees own body",[x for x in l["notes"] if x["id"]==nid][0]["body"]=="gizli mətn")
s,r=call("PATCH",f"/rest/v1/love_notes?id=eq.{nid}&select=id",A,{"title":"S2","body":"yeni","unlock_at":None},RET); chk("A edits locked note + unlock now (null)",s==200 and len(r)==1,(s,r))
l=rpc("list_love_notes",B); chk("B sees body after unlock",[x for x in l["notes"] if x["id"]==nid][0]["body"]=="yeni",l)
r=rpc("delete_love_note",A,{"p_id":nid}); chk("delete unlocked note refused or ok (info)",True,r); print("   delete_love_note after unlock ->",r)
# time capsule
cid=str(uuid.uuid4()); op=iso(now+datetime.timedelta(days=8))
s,r=call("POST","/rest/v1/time_capsules",A,{"id":cid,"couple_id":C,"title":"Kapsul","open_at":op},{"Prefer":"return=minimal"}); chk("A creates capsule",s==201,(s,r))
s,r=call("POST","/rest/v1/capsule_entries",A,{"capsule_id":cid,"couple_id":C,"body":"A məktubu"},{"Prefer":"return=minimal"}); chk("A adds entry",s==201,(s,r))
s,r=call("POST","/rest/v1/capsule_entries",B,{"capsule_id":cid,"couple_id":C,"body":"B məktubu"},{"Prefer":"return=minimal"}); chk("B adds entry",s==201,(s,r))
l=rpc("list_time_capsules",B); c0=l["capsules"][0]; chk("B sees capsule count=2 sealed",c0["entry_count"]==2 and not c0["is_open"],l)
s,r=call("GET","/rest/v1/capsule_entries?select=body",B); chk("B sees only own entry while sealed",len(r)==1 and r[0]["body"]=="B məktubu",r)
# mood
r=rpc("check_in_mood",A,{"p_day":day,"p_mood":"good","p_note":"ok"}); chk("A mood check-in",r.get("ok"),r)
r=rpc("check_in_mood",A,{"p_day":day,"p_mood":"great","p_note":"upd"}); chk("A mood update same day",r.get("ok"),r)
r=rpc("get_partner_mood",B); chk("B can't see A mood (not opted in)",r.get("visible") is False,r)
for t in (A,B):
    uid=me_a if t==A else me_b
    s,x=call("POST","/rest/v1/user_settings?on_conflict=user_id",t,{"user_id":uid,"share_mood":True},{"Prefer":"resolution=merge-duplicates,return=minimal"}); chk("settings upsert share_mood",s in(200,201,204),(s,x))
    s,x=call("POST","/rest/v1/user_settings?on_conflict=user_id",t,{"user_id":uid,"send_read_receipts":True},{"Prefer":"resolution=merge-duplicates,return=minimal"}); chk("settings upsert 2nd column keeps first",s in(200,201,204),(s,x))
s,x=call("GET","/rest/v1/user_settings?select=share_mood,send_read_receipts&user_id=eq."+me_a,A); chk("both columns persisted",x and x[0]["share_mood"] and x[0]["send_read_receipts"],x)
r=rpc("get_partner_mood",B); chk("B sees A mood after both opt in",r.get("visible") is True and r.get("mood")=="great",r)
r=rpc("get_partner_privacy",B); chk("partner privacy can_show_mood",r.get("can_show_mood") is True,r)
# read receipts
s,m=call("POST","/rest/v1/rpc/send_message",A,{"p_client_message_id":str(uuid.uuid4()),"p_body":"hey"}); mid=m["id"]
r=rpc("mark_read",B,{"p_up_to_message_id":mid}); chk("B mark_read records (opted in)",r.get("ok") and r.get("marked")==1,r)
# daily question
q=rpc("get_daily_question",A); chk("A gets daily question",q.get("ok"),q); qid=q["question"]["id"]
r=rpc("submit_daily_answer",A,{"p_question_id":qid,"p_answer":"cavab A"}); chk("A answers",r.get("ok") and r.get("partner_answer") is None,r)
q=rpc("get_daily_question",B); chk("B sees partner_answered, answer hidden",q.get("partner_answered") is True and q.get("partner_answer") is None,q)
r=rpc("submit_daily_answer",B,{"p_question_id":qid,"p_answer":"cavab B"}); chk("B answers -> reveals A's",(r.get("partner_answer") or {}).get("text")=="cavab A",r)
q=rpc("get_daily_question",A); chk("A sees B's answer now",(q.get("partner_answer") or {}).get("text")=="cavab B",q)
r=rpc("list_daily_history",A,{"p_limit":30}); chk("history has 1",r.get("ok") and len(r.get("items",[]))==1,r)
r=rpc("set_active_pack",A,{"p_pack_id":"deep-talks"}); chk("set_active_pack",r.get("ok"),r)
s,x=call("GET",f"/rest/v1/couple_settings?select=active_pack_id&couple_id=eq.{C}",B); chk("B reads active pack",x and x[0]["active_pack_id"]=="deep-talks",x)
# savings
gid=str(uuid.uuid4())
s,r=call("POST","/rest/v1/savings_goals?select=id,target_amount",A,{"id":gid,"couple_id":C,"name":"Ev","icon":"house","target_amount":250000.5,"currency_code":"EUR","target_date":"2030-01-01"},RET); chk("A creates goal",s==201,r)
cid1=str(uuid.uuid4())
s,r=call("POST","/rest/v1/savings_contributions?select=id",A,{"id":cid1,"couple_id":C,"goal_id":gid,"entry_date":day,"amount":300.25,"contributor_id":me_b,"note":""},RET); chk("A logs contribution by B",s==201,r)
s,r=call("GET",f"/rest/v1/savings_goals?select=id,name,target_amount,target_date,created_by&deleted_at=is.null",B); chk("B sees goal",s==200 and len(r)==1,r)
s,r=call("PATCH",f"/rest/v1/savings_contributions?id=eq.{cid1}&deleted_at=is.null&select=id",B,{"entry_date":day,"amount":400,"contributor_id":me_b,"note":"edit"},RET); chk("B edits contribution",s==200 and len(r)==1,(s,r))
p=rpc("savings_goal_progress",A,{"p_goal_id":gid}); chk("progress saved=400",p.get("ok") and float(p["saved"])==400.0,p)
s,r=call("PATCH",f"/rest/v1/savings_contributions?id=eq.{cid1}&deleted_at=is.null&select=id",A,{"deleted_at":iso(now)},RET); chk("soft delete contribution via PATCH",s==200 and len(r)==1,(s,r))
s,r=call("GET","/rest/v1/savings_contributions?select=id&deleted_at=is.null",B); chk("B no longer sees it",r==[],r)
# budget
bid=str(uuid.uuid4())
s,r=call("POST","/rest/v1/monthly_date_budgets",A,{"id":bid,"couple_id":C,"monthly_amount":150,"currency_code":"EUR"},{"Prefer":"return=minimal"}); chk("A creates budget",s==201,(s,r))
s,r=call("PATCH",f"/rest/v1/monthly_date_budgets?id=eq.{bid}&deleted_at=is.null&select=id",B,{"monthly_amount":200,"currency_code":"EUR"},RET); chk("B edits budget",s==200 and len(r)==1,(s,r))
eid=str(uuid.uuid4())
s,r=call("POST","/rest/v1/budget_expenses",B,{"id":eid,"couple_id":C,"spent_on":day,"amount":42.5,"category":"dinner","paid_by":me_a,"note":"","linked_title":""},{"Prefer":"return=minimal"}); chk("B logs expense paid by A",s==201,(s,r))
s,r=call("GET","/rest/v1/budget_expenses?select=amount,category,paid_by,created_by&deleted_at=is.null",A); chk("A sees expense (category lowercase)",s==200 and r and r[0]["category"]=="dinner",r)
# memories
mid2=str(uuid.uuid4())
s,r=call("POST","/rest/v1/memories?select=id,created_by",A,{"id":mid2,"couple_id":C,"title":"Sahil","note":"gözəl","memory_date":day},RET); chk("A creates memory",s==201,r)
s,r=call("GET","/rest/v1/memories?select=id,title,created_by,memory_media(media_path,position)&deleted_at=is.null&order=memory_date.desc,created_at.desc&limit=500",B); chk("B sees memory with embed",s==200 and len(r)==1 and r[0]["memory_media"]==[],(s,r))
s,r=call("PATCH",f"/rest/v1/memories?id=eq.{mid2}&select=id",B,{"title":"x","note":"","memory_date":day},RET); chk("B cannot edit A's memory",s==200 and r==[],(s,r))
r=rpc("delete_memory",B,{"p_id":mid2}); chk("B cannot delete A's memory",not r.get("ok"),r)
r=rpc("delete_memory",A,{"p_id":mid2}); chk("A deletes memory",r.get("ok"),r)
# games
g=rpc("create_game",A,{"p_game_type":"tic_tac_toe","p_initial_state":{"cells":[None]*9,"current":"x"}}); chk("A creates game",g.get("ok"),g); gid2=g["id"]
r=rpc("join_game",B,{"p_game_id":gid2}); chk("B joins",r.get("ok"),r)
st={"cells":["x"]+[None]*8,"current":"o"}
r=rpc("submit_move",A,{"p_game_id":gid2,"p_expected_version":r["version"],"p_move":{"cell":0},"p_new_state":st}); chk("A moves",r.get("ok"),r)
s,x=call("GET","/rest/v1/game_sessions?select=state,turn_user_id,version,status",B); chk("B polls and sees A's move + camelCase round trip",x and x[0]["state"]["cells"][0]=="x" and x[0]["turn_user_id"]==me_b,x)
r=rpc("submit_move",A,{"p_game_id":gid2,"p_expected_version":x[0]["version"],"p_move":{},"p_new_state":st}); chk("A out-of-turn rejected",r.get("code")=="NOT_YOUR_TURN",r)
r=rpc("resign_game",B,{"p_game_id":gid2}); chk("B resigns",r.get("ok") and r.get("winner_id")==me_a,r)
print("\nFAILS:",[n for n,o,i in res if not o])
