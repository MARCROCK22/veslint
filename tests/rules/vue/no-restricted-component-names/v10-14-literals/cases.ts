import Vue from 'vue'
Vue.component('a', { name: 12 })
Vue.component('a', { name: /x/ })
Vue.component('a', { name: null })
Vue.component('a', { name: `Disallowed` })
Vue.component('a', { name: `Dis${1}` })
Vue.component('a', { name: true })
Vue.component('a', { name: '' })
