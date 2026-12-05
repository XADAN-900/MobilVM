package org.json;

/** Yalnızca CI'daki QEMU açılış testi için: VmConfig derlensin diye en küçük JSONObject (Android'de gerçeği var). */
public class JSONObject {
    public static final Object NULL = new Object();
    public JSONObject(java.util.Map<?, ?> m) { }
    public java.util.Iterator<String> keys() { return java.util.Collections.emptyIterator(); }
    public Object opt(String k) { return null; }
}
