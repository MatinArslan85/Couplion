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
# chat
s,r=call("POST","/rest/v1/rpc/send_message",A,{"p_client_message_id":str(uuid.uuid4()),"p_body":"salam"}); chk("A sends chat",r.get("ok"),r)
s,m=call("GET","/rest/v1/messages?select=body",B); chk("B reads chat",s==200 and m and m[0]["body"]=="salam",m)
# bucket
bid=str(uuid.uuid4())
s,r=call("POST","/rest/v1/bucket_items?select=id,title,note,added_by,is_done,completed_by,completed_at",A,{"id":bid,"couple_id":C,"title":"Paris","note":"x"},RET); chk("A adds bucket",s==201,r)
s,r=call("GET","/rest/v1/bucket_items?select=id,added_by&deleted_at=is.null",B); chk("B sees bucket, added_by=A",s==200 and r and r[0]["added_by"]==me_a,r)
s,r=call("PATCH",f"/rest/v1/bucket_items?id=eq.{bid}&select=is_done,completed_by",B,{"is_done":True},RET); chk("B completes bucket (completed_by=B)",s==200 and r and r[0]["completed_by"]==me_b,r)
s,r=call("POST","/rest/v1/rpc/delete_shared_item",A,{"p_kind":"bucket","p_id":bid}); chk("A deletes bucket via RPC",r.get("ok"),r)
s,r=call("GET","/rest/v1/bucket_items?select=id&deleted_at=is.null",B); chk("B no longer sees it",r==[],r)
# date ideas upsert
for i in (1,2):
    s,r=call("POST","/rest/v1/date_idea_states?on_conflict=couple_id,idea_id",A,{"couple_id":C,"idea_id":"cozy-movie","saved":True,"done":False,"favorited":i==2},{"Prefer":"resolution=merge-duplicates,return=minimal"}); chk(f"A date idea upsert #{i}",s in(200,201,204),(s,r))
s,r=call("GET","/rest/v1/date_idea_states?select=idea_id,favorited",B); chk("B sees date idea state",s==200 and r and r[0]["favorited"] is True,r)
# long distance
s,r=call("POST","/rest/v1/long_distance_zones?on_conflict=couple_id,user_id",A,{"couple_id":C,"user_id":me_b,"timezone":"Europe/Berlin"},{"Prefer":"resolution=merge-duplicates,return=minimal"}); chk("A sets partner tz",s in(200,201,204),(s,r))
s,r=call("POST","/rest/v1/long_distance_settings?on_conflict=couple_id",A,{"couple_id":C,"next_meeting_at":iso(now+datetime.timedelta(days=9)),"next_meeting_label":"Paris"},{"Prefer":"resolution=merge-duplicates,return=minimal"}); chk("A sets next meeting",s in(200,201,204),(s,r))
s,r=call("POST","/rest/v1/watch_plans?select=id,title,starts_at",A,{"couple_id":C,"title":"Movie","starts_at":iso(now+datetime.timedelta(days=1))},RET); chk("A adds watch plan",s==201,r)
s,r=call("GET","/rest/v1/watch_plans?select=id&deleted_at=is.null",B); chk("B sees watch plan",s==200 and len(r)==1,r)
# wishlist
w1,w2,w3=[str(uuid.uuid4()) for _ in range(3)]
for wid,owner in ((w1,me_a),(w2,None)):
    b={"id":wid,"couple_id":C,"title":"Saat","category":"fashion","currency_code":"EUR","note":"","priority":1,"is_got":False,"price":199.5}
    if owner: b["owner_user_id"]=owner
    s,r=call("POST","/rest/v1/wish_items?select=id,owner_user_id,created_by",A,b,RET); chk(f"A adds wish owner={'A' if owner else 'shared'}",s==201,r)
s,r=call("GET","/rest/v1/wish_items?select=id&deleted_at=is.null",B); chk("B sees both wishes",s==200 and len(r)==2,r)
s,r=call("PATCH",f"/rest/v1/wish_items?id=eq.{w1}&select=id",B,{"title":"hack"},RET); chk("B cannot edit A's wish",s==200 and r==[],(s,r))
s,r=call("POST","/rest/v1/rpc/delete_shared_item",B,{"p_kind":"wish","p_id":w1}); chk("B cannot delete A's wish (FORBIDDEN)",r.get("code")=="FORBIDDEN",r)
s,r=call("PATCH",f"/rest/v1/wish_items?id=eq.{w2}&select=title",B,{"title":"Saat 2","price":None,"url":None},RET); chk("B edits shared wish incl. null price/url",s==200 and r and r[0]["title"]=="Saat 2",(s,r))
s,r=call("POST","/rest/v1/wish_items?select=id",B,{"id":str(uuid.uuid4()),"couple_id":C,"owner_user_id":me_a,"title":"spoof","category":"tech","currency_code":"EUR","note":"","priority":0,"is_got":False},RET); chk("B cannot create wish owned by A",s>=400,(s,r))
# calendar
ev=str(uuid.uuid4())
s,r=call("POST","/rest/v1/calendar_events",A,{"id":ev,"couple_id":C,"title":"Dinner","type":"date","starts_at":iso(now+datetime.timedelta(days=2)),"repeats_yearly":False},{"Prefer":"return=minimal"}); chk("A adds event",s==201,(s,r))
s,r=call("POST","/rest/v1/event_reminders?on_conflict=event_id,user_id",A,{"couple_id":C,"event_id":ev,"reminder":"one_day"},{"Prefer":"resolution=merge-duplicates,return=minimal"}); chk("A reminder upsert (user_id defaulted)",s in(200,201,204),(s,r))
s,r=call("POST","/rest/v1/event_reminders?on_conflict=event_id,user_id",B,{"couple_id":C,"event_id":ev,"reminder":"one_hour"},{"Prefer":"resolution=merge-duplicates,return=minimal"}); chk("B own reminder upsert",s in(200,201,204),(s,r))
s,r=call("GET","/rest/v1/event_reminders?select=event_id,reminder",B); chk("B sees only own reminder",s==200 and len(r)==1 and r[0]["reminder"]=="one_hour",r)
s,r=call("GET","/rest/v1/calendar_events?select=id,title,type,starts_at,repeats_yearly",B); chk("B sees event",s==200 and len(r)==1,r)
s,r=call("PATCH",f"/rest/v1/calendar_events?id=eq.{ev}&select=id",B,{"title":"Dinner 2","type":"date","starts_at":iso(now+datetime.timedelta(days=3)),"repeats_yearly":False},RET); chk("B edits event",s==200 and len(r)==1,(s,r))
# outsider & anon
s,r=call("GET","/rest/v1/wish_items?select=id",None); chk("anon denied",s in(401,403) or r==[],(s,r))
# unpair
s,r=call("POST","/rest/v1/rpc/leave_couple",B,{}); chk("B leaves couple",r.get("ok"),r)
s,r=call("GET","/rest/v1/wish_items?select=id",B); chk("B (unpaired) sees nothing",r==[],r)
s,r=call("POST","/rest/v1/rpc/send_message",B,{"p_client_message_id":str(uuid.uuid4()),"p_body":"x"}); chk("B cannot chat after leaving",not r.get("ok"),r)
print("\nFAILS:",[n for n,o,i in res if not o])
