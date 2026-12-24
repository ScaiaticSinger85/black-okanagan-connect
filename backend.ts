import {createClient} from "@supabase/supabase-js";
import {DEMO,PEOPLE,uid,type Item,type Profile} from "./data";
const url=import.meta.env.VITE_SUPABASE_URL,key=import.meta.env.VITE_SUPABASE_ANON_KEY;
export const supabase=url&&key?createClient(url,key,{auth:{persistSession:true,autoRefreshToken:true,detectSessionInUrl:true}}):null;
export const live=!!supabase;
export const demoProfile:Profile={id:"demo-local",display_name:"Demo member",username:"demo",bio:"Exploring my community",location:"Kelowna",interests:["Community","Food","Events"],demo:true};
export type Comment={id:string;item_id:string;author_id:string;author_name:string;body:string;parent_id?:string|null;created_at:string};
export type Review={id:string;item_id:string;user_id:string;author_name:string;rating:number;body:string;created_at:string};
export type Notification={id:string;user_id:string;body:string;read:boolean;created_at:string};
export type Message={id:string;sender_id:string;recipient_id:string;body:string;read:boolean;created_at:string};
export type Report={id:string;reporter_id:string;target_id:string;target_type:string;reason:string;status:string;created_at:string};
export type Data={items:Item[];profiles:Profile[];comments:Comment[];reviews:Review[];reactions:{item_id:string;user_id:string;type:string}[];follows:{follower_id:string;target_id:string}[];blocks:{blocker_id:string;blocked_id:string}[];messages:Message[];notifications:Notification[];reports:Report[]};
export const EMPTY:Data={items:[],profiles:[],comments:[],reviews:[],reactions:[],follows:[],blocks:[],messages:[],notifications:[],reports:[]};
const initial:Data={...EMPTY,items:DEMO,profiles:PEOPLE};
export function read<T>(k:string,f:T):T{try{return JSON.parse(localStorage.getItem("boc:"+k)||"null")??f}catch{return f}}
export function write<T>(k:string,v:T){localStorage.setItem("boc:"+k,JSON.stringify(v))}
export async function load():Promise<Data>{if(!supabase)return read("data",initial);let d={...EMPTY};await Promise.all((Object.keys(d) as (keyof Data)[]).map(async k=>{const {data,error}=await supabase!.from(k).select("*").limit(500);if(error)throw error;(d as any)[k]=data||[]}));return d}
export async function save<K extends keyof Data>(table:K,row:Data[K][number],keys="id"){let cols=keys.split(",");if(supabase){let q=supabase.from(table).select(keys);for(let k of cols)q=q.eq(k,(row as any)[k]);let {data,error}=await q.maybeSingle();if(error)throw error;if(data){let update=supabase.from(table).update(row);for(let k of cols)update=update.eq(k,(row as any)[k]);let r=await update;if(r.error)throw r.error}else{let r=await supabase.from(table).insert(row);if(r.error)throw r.error}return}let d=read("data",initial);(d as any)[table]=[...(d[table] as any[]).filter(x=>!cols.every(k=>x[k]===(row as any)[k])),row];write("data",d)}
export async function remove<K extends keyof Data>(table:K,match:Record<string,string>){if(supabase){let q=supabase.from(table).delete();for(let [k,v]of Object.entries(match))q=q.eq(k,v);const {error}=await q;if(error)throw error;return}let d=read("data",initial);(d as any)[table]=(d[table]as any[]).filter(x=>!Object.entries(match).every(([k,v])=>x[k]===v));write("data",d)}
export async function photo(file:File,user:string):Promise<string>{if(!["image/jpeg","image/png","image/webp"].includes(file.type)||file.size>5*1024*1024)throw new Error("Choose a JPG, PNG or WebP under 5 MB.");if(!supabase)return new Promise((resolve,reject)=>{const r=new FileReader();r.onload=()=>resolve(String(r.result));r.onerror=reject;r.readAsDataURL(file)});const path=user+"/"+uid()+"."+file.type.split("/")[1];const {error}=await supabase.storage.from("community-media").upload(path,file);if(error)throw error;return supabase.storage.from("community-media").getPublicUrl(path).data.publicUrl}
