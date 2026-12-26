/// What the phone view of the preview shows where a real phone has its own: made-up people
/// and the names of a few payment apps.
library;

import '../services/contacts.dart' show PhoneContact;
import '../services/pay.dart' show PayApp;

const exampleContacts = [
  PhoneContact('Aditi Menon', phone: '90000 00011'),
  PhoneContact('Amma', phone: '90000 00012'),
  PhoneContact('Arjun', phone: '90000 00013'),
  PhoneContact('Bhavesh Office', phone: '90000 00014'),
  PhoneContact('Chitra Aunty', phone: '90000 00015'),
  PhoneContact('Deepak', phone: '90000 00016'),
  PhoneContact('Deepak', phone: '90000 00017'),
  PhoneContact('Farah Khan', phone: '90000 00018'),
  PhoneContact('Gopal Milk', phone: '90000 00019'),
  PhoneContact('Harini', phone: '90000 00020'),
  PhoneContact('Ishaan Flat 402', phone: '90000 00021'),
  PhoneContact('Kabir', phone: '90000 00022'),
  PhoneContact('Lakshmi', phone: '90000 00023'),
  PhoneContact('Meera Nair', phone: '90000 00024'),
  PhoneContact('Nikhil Gym', phone: '90000 00025'),
  PhoneContact('Priya', phone: '90000 00026'),
  PhoneContact('Rohan Verma', phone: '90000 00027'),
  PhoneContact('Sahil', phone: '90000 00028'),
  PhoneContact('Tanvi', phone: '90000 00029'),
  PhoneContact('Uday Plumber', phone: '90000 00030'),
  PhoneContact('Varun', phone: '90000 00031'),
  PhoneContact('Yash', phone: '90000 00032'),
  PhoneContact('Zoya', phone: '90000 00033'),
];

const examplePayApps = [
  PayApp('com.google.android.apps.nbu.paisa.user', 'GPay'),
  PayApp('com.phonepe.app', 'PhonePe'),
  PayApp('net.one97.paytm', 'Paytm'),
  PayApp('in.org.npci.upiapp', 'BHIM'),
  PayApp('com.dreamplug.androidapp', 'CRED'),
];
